"""Download pretrained diabetic-retinopathy CNN weights.

Two strategies, tried in order:

1. HF_MODEL_ID env var or --repo: a specific HuggingFace repo.
   - If the repo contains .pt/.pth/.bin weight files they are converted to
     ai_service/models/dr_model.pt (ResNet-50 state dict).
   - If it is a transformers image-classification model it is saved to
     ai_service/models/hf_model/ instead.

2. Fallback candidates: well-known public DR classifiers on the Hub.

Usage:
  python download_model.py                 # try fallbacks
  set HF_MODEL_ID=<org/model> & python download_model.py
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

MODELS_DIR = Path(__file__).resolve().parent / "models"

# Candidate repos known to host DR / APTOS-finetuned classifiers.
# Order matters; the first one that loads wins.
FALLBACK_REPOS = [
    "Jayanth2002/vit-base-patch16-224-finetuned-aptos2019-blindness-detection",
    "Jayanth2002/dinov2-base-finetuned-BRSET",
    "Being-Super/retinal-disease-classification",
]


def try_transformers_repo(repo_id: str) -> bool:
    """Save a transformers image-classification model into models/hf_model."""
    try:
        from transformers import AutoModelForImageClassification, AutoProcessor
    except ImportError:
        print("transformers not installed - skipping transformers-style repos")
        return False
    try:
        print(f"Trying transformers model: {repo_id}")
        model = AutoModelForImageClassification.from_pretrained(repo_id)
        out = MODELS_DIR / "hf_model"
        out.mkdir(parents=True, exist_ok=True)
        model.save_pretrained(out)
        try:  # best effort processor save
            AutoProcessor.from_pretrained(repo_id).save_pretrained(out)
        except Exception:
            pass
        print(f"Saved HuggingFace model to {out}")
        return True
    except Exception as exc:
        print(f"  failed: {exc}")
        return False


def try_weight_file_repo(repo_id: str) -> bool:
    """Download raw state-dict weights and convert to dr_model.pt."""
    try:
        from huggingface_hub import hf_hub_download, list_repo_files
        import torch

        files = [f for f in list_repo_files(repo_id) if f.endswith((".pt", ".pth", ".bin"))]
        if not files:
            print(f"  no raw weight files in {repo_id}")
            return False
        print(f"Trying weight file from {repo_id}: {files[0]}")
        path = hf_hub_download(repo_id, files[0])
        ckpt = torch.load(path, map_location="cpu", weights_only=False)
        state_dict = ckpt.get("state_dict", ckpt) if isinstance(ckpt, dict) else ckpt
        # Only usable directly if keys match torchvision resnet50.
        import torch.nn as nn
        from torchvision import models as tvm

        probe = tvm.resnet50(weights=None)
        probe.fc = nn.Linear(probe.fc.in_features, 5)
        try:
            probe.load_state_dict(state_dict)
        except RuntimeError:
            print("  weight shapes do not match ResNet-50 - skipping")
            return False
        MODELS_DIR.mkdir(parents=True, exist_ok=True)
        torch.save(
            {
                "state_dict": state_dict,
                "arch": "resnet50",
                "classes": ["No DR", "Mild NPDR", "Moderate NPDR", "Severe NPDR", "Proliferative DR"],
                "version": repo_id.replace("/", "-"),
                "source": repo_id,
            },
            MODELS_DIR / "dr_model.pt",
        )
        print(f"Saved ResNet-50 weights to {MODELS_DIR / 'dr_model.pt'}")
        return True
    except Exception as exc:
        print(f"  failed: {exc}")
        return False


def main() -> int:
    repo = os.environ.get("HF_MODEL_ID") or (sys.argv[1] if len(sys.argv) > 1 else None)
    candidates = [repo] if repo else []
    candidates += [r for r in FALLBACK_REPOS if r != repo]

    for candidate in candidates:
        if try_weight_file_repo(candidate):
            print("
Done. Restart the AI service to load the new weights.")
            return 0
        if try_transformers_repo(candidate):
            print("
Done. Restart the AI service to load the new weights.")
            return 0

    print(
        "
Could not download pretrained DR weights automatically.
"
        "Options:
"
        "  1. pip install transformers huggingface_hub, then retry
"
        "  2. Set HF_MODEL_ID to a specific HuggingFace DR model and retry
"
        "  3. Train your own CNN with:  python train.py --images-dir <dir> --labels-csv <csv>
"
        "     (works with Kaggle APTOS 2019 or EyePACS datasets)"
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())