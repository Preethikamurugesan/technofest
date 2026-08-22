"""CNN inference core for diabetic retinopathy (DR) grading.

Loads a trained CNN (torchvision ResNet-50 by default, or a HuggingFace
image-classification model), runs preprocessing, 5-class DR grading
(0 = No DR ... 4 = Proliferative DR), Grad-CAM explainability and
attention-region extraction.

Weights are loaded from ai_service/models/:
  - dr_model.pt   : torchvision ResNet-50 state dict (produced by train.py
                    or download_model.py)
  - hf_model/     : HuggingFace transformers model directory (optional)
"""
from __future__ import annotations

import base64
import io
import time
from pathlib import Path

import numpy as np
import torch
import torch.nn as nn
from PIL import Image, ImageFilter
from torchvision import models, transforms

LABELS = ["No DR", "Mild NPDR", "Moderate NPDR", "Severe NPDR", "Proliferative DR"]
MODELS_DIR = Path(__file__).resolve().parent / "models"
DEFAULT_IMAGE_SIZE = 224
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]


# --------------------------------------------------------------------------- #
# Model construction / loading
# --------------------------------------------------------------------------- #
def build_resnet50(num_classes: int = 5) -> nn.Module:
    model = models.resnet50(weights=None)
    model.fc = nn.Linear(model.fc.in_features, num_classes)
    return model


class DRModel:
    """Wraps a trained DR classifier and exposes predict()/grad_cam()."""

    def __init__(self) -> None:
        self.model: nn.Module | None = None
        self.arch: str | None = None          # "resnet50" | "hf"
        self.image_size: int = DEFAULT_IMAGE_SIZE
        self.preprocess_mode: str = "standard"  # "standard" | "bengraham"
        self.classes: list[str] = list(LABELS)
        self.version: str = "unloaded"
        self.source: str = "none"             # none | local | huggingface
        self.val_qwk: float | None = None
        self.trained_at: str | None = None

    # ------------------------------------------------------------------ load
    def load(self) -> str:
        """Load weights from disk. Returns a human-readable status string."""
        pt_path = MODELS_DIR / "dr_model.pt"
        hf_dir = MODELS_DIR / "hf_model"

        if pt_path.exists():
            ckpt = torch.load(pt_path, map_location="cpu", weights_only=False)
            if isinstance(ckpt, dict) and "state_dict" in ckpt:
                state_dict = ckpt["state_dict"]
                self.arch = ckpt.get("arch", "resnet50")
                self.image_size = int(ckpt.get("image_size", DEFAULT_IMAGE_SIZE))
                self.preprocess_mode = ckpt.get("preprocess", "standard")
                self.classes = ckpt.get("classes", list(LABELS))
                self.version = ckpt.get("version", pt_path.stem)
                self.val_qwk = ckpt.get("val_qwk")
                self.trained_at = ckpt.get("trained_at")
            else:  # raw state dict
                state_dict = ckpt
                self.arch = "resnet50"
                self.version = pt_path.stem
            if self.arch != "resnet50":
                raise ValueError(f"Unsupported arch in checkpoint: {self.arch}")
            model = build_resnet50(len(self.classes))
            model.load_state_dict(state_dict)
            model.eval()
            self.model = model
            self.source = "local"
            return f"Loaded ResNet-50 weights from {pt_path.name} (version {self.version})"

        if hf_dir.exists() and (hf_dir / "config.json").exists():
            try:
                from transformers import AutoModelForImageClassification
            except ImportError as exc:  # pragma: no cover
                raise RuntimeError(
                    "HuggingFace model found but 'transformers' is not installed. "
                    "Run: pip install transformers"
                ) from exc
            model = AutoModelForImageClassification.from_pretrained(hf_dir)
            model.eval()
            self.model = model
            self.arch = "hf"
            self.image_size = int(getattr(model.config, "image_size", 224) or 224)
            id2label = getattr(model.config, "id2label", None) or {}
            if id2label:
                self.classes = [id2label[i] for i in sorted(id2label)]
            self.version = hf_dir.name
            self.source = "huggingface"
            return f"Loaded HuggingFace model from {hf_dir}"

        self.model = None
        self.source = "none"
        self.version = "unloaded"
        return (
            "No DR model weights found. Run download_model.py to fetch pretrained "
            "weights, or train.py to train on your own dataset."
        )

    # ------------------------------------------------------------- properties
    @property
    def loaded(self) -> bool:
        return self.model is not None

    def model_version(self) -> str:
        arch = self.arch or "cnn"
        return f"{arch}-dr-{self.version}"

    # ----------------------------------------------------------- preprocessing
    def _ben_graham(self, img: Image.Image) -> Image.Image:
        """Ben Graham preprocessing (APTOS winner): highlight lesions by
        subtracting a heavy Gaussian blur, then re-normalize brightness."""
        radius = max(1.0, self.image_size / 30.0)
        arr = np.asarray(img).astype(np.float32)
        blur = np.asarray(img.filter(ImageFilter.GaussianBlur(radius=radius))).astype(np.float32)
        out = arr * 4.0 - blur * 4.0 + 128.0
        return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))

    def preprocess(self, img: Image.Image) -> torch.Tensor:
        img = img.convert("RGB")
        if self.preprocess_mode == "bengraham":
            img = self._ben_graham(img)
        pipeline = transforms.Compose(
            [
                transforms.Resize((self.image_size, self.image_size)),
                transforms.ToTensor(),
                transforms.Normalize(IMAGENET_MEAN, IMAGENET_STD),
            ]
        )
        return pipeline(img).unsqueeze(0)  # [1,3,H,W]

    # ---------------------------------------------------------------- forward
    def _logits(self, x: torch.Tensor) -> torch.Tensor:
        assert self.model is not None
        with torch.no_grad():
            out = self.model(x)
        if isinstance(out, dict):          # HF transformers
            out = out.get("logits")
        elif hasattr(out, "logits"):       # HF model output object
            out = out.logits
        return out

    # ---------------------------------------------------------------- predict
    def predict(self, img: Image.Image) -> dict:
        if not self.loaded:
            raise RuntimeError("Model not loaded")
        started = time.perf_counter()
        x = self.preprocess(img)
        logits = self._logits(x)[0]
        probs = torch.softmax(logits, dim=0).tolist()
        grade = int(max(range(len(probs)), key=lambda i: probs[i]))
        elapsed_ms = int((time.perf_counter() - started) * 1000)
        return {
            "grade": grade,
            "grade_label": self.classes[grade] if grade < len(self.classes) else LABELS[grade],
            "confidence": round(probs[grade], 4),
            "probabilities": [
                {"label": (self.classes[i] if i < len(self.classes) else LABELS[i]), "probability": round(p, 4)}
                for i, p in enumerate(probs)
            ],
            "inference_ms": elapsed_ms,
        }

    # --------------------------------------------------------------- grad-cam
    def grad_cam(self, img: Image.Image) -> dict | None:
        """Grad-CAM heatmap for the predicted class (ResNet-50 only).

        Returns {"heatmap_png": <base64 data URL>, "cam": np.ndarray} or None
        when the architecture does not support it.
        """
        if not self.loaded or self.arch != "resnet50":
            return None
        model = self.model
        assert model is not None
        x = self.preprocess(img)
        activations: dict[str, torch.Tensor] = {}

        target_layer = model.layer4[-1]

        def forward_hook(_m, _i, output):
            activations["act"] = output.detach()

        def backward_hook(_m, _gi, grad_out):
            activations["grad"] = grad_out[0].detach()

        h1 = target_layer.register_forward_hook(forward_hook)
        h2 = target_layer.register_full_backward_hook(backward_hook)
        try:
            out = model(x)
            logits = out if torch.is_tensor(out) else out.logits
            cls = int(logits[0].argmax())
            score = logits[0, cls]
            model.zero_grad()
            score.backward()
            weights = activations["grad"].mean(dim=(2, 3), keepdim=True)   # [1,C,1,1]
            cam = (weights * activations["act"]).sum(dim=1).squeeze(0)     # [H,W]
            cam = torch.relu(cam)
            cam = cam / (cam.max() + 1e-8)
            cam_np = cam.cpu().numpy()
        finally:
            h1.remove()
            h2.remove()

        overlay = self._overlay(img, cam_np)
        return {"heatmap_png": overlay, "cam": cam_np}

    # ------------------------------------------------------------- utilities
    def _overlay(self, img: Image.Image, cam: np.ndarray) -> str:
        """Blend jet-colormapped CAM over the original image; return base64 PNG."""
        base = img.convert("RGB").resize((512, 512))
        cam_img = Image.fromarray((cam * 255).astype(np.uint8)).resize((512, 512), Image.BILINEAR)
        heat = np.asarray(cam_img).astype(np.float32) / 255.0
        jet = _jet_colormap(heat)
        blended = (0.55 * np.asarray(base).astype(np.float32) + 0.45 * jet * 255.0)
        out = Image.fromarray(np.clip(blended, 0, 255).astype(np.uint8))
        buf = io.BytesIO()
        out.save(buf, format="PNG", optimize=True)
        return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def _jet_colormap(v: np.ndarray) -> np.ndarray:
    x = np.clip(v, 0.0, 1.0)
    r = np.clip(1.5 - np.abs(4 * x - 3), 0, 1)
    g = np.clip(1.5 - np.abs(4 * x - 2), 0, 1)
    b = np.clip(1.5 - np.abs(4 * x - 1), 0, 1)
    return np.stack([r, g, b], axis=-1)


def attention_regions(cam: np.ndarray, top_k: int = 3) -> list[dict]:
    """Extract top attention regions from a CAM via connected components.

    These are model-attention areas, NOT clinically validated lesion labels.
    """
    h, w = cam.shape
    thr = 0.5 * float(cam.max()) if cam.max() > 0 else 1.0
    mask = cam >= thr
    visited = np.zeros_like(mask, dtype=bool)
    regions: list[dict] = []

    def bfs(sy: int, sx: int) -> list[tuple[int, int]]:
        stack = [(sy, sx)]
        cells: list[tuple[int, int]] = []
        visited[sy, sx] = True
        while stack:
            y, x = stack.pop()
            cells.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    stack.append((ny, nx))
        return cells

    for sy in range(h):
        for sx in range(w):
            if mask[sy, sx] and not visited[sy, sx]:
                cells = bfs(sy, sx)
                acts = [float(cam[y, x]) for y, x in cells]
                cy = sum(y for y, _ in cells) / len(cells)
                cx = sum(x for _, x in cells) / len(cells)
                regions.append(
                    {
                        "type": "attention-region",
                        "confidence": round(float(np.mean(acts)), 3),
                        "region": f"{cx / w * 100:.0f}%,{cy / h * 100:.0f}%",
                        "area_pct": round(len(cells) / (h * w) * 100, 1),
                    }
                )

    regions.sort(key=lambda r: r["confidence"], reverse=True)
    return regions[:top_k]


# Module-level singleton used by the FastAPI app.
dr_model = DRModel()