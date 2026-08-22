"""Retina-AI CNN service.

FastAPI microservice that grades fundus images for diabetic retinopathy
using a trained CNN (see dr_model.py) and returns Grad-CAM explainability.

Endpoints:
  GET  /health   -> model/service status
  POST /predict  -> {image: <data URL>} -> DR grade, probabilities,
                    Grad-CAM overlay, attention regions

Run:
  .venv\\Scripts\\python.exe -m uvicorn app:app --host 127.0.0.1 --port 8001
"""
from __future__ import annotations

import base64
import binascii
import re
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from PIL import Image, UnidentifiedImageError
from pydantic import BaseModel

from dr_model import LABELS, attention_regions, dr_model

MAX_IMAGE_BYTES = 25 * 1024 * 1024
_DATA_URL_RE = re.compile(r"^data:image/(png|jpeg|jpg);base64,[A-Za-z0-9+/=]+$")


@asynccontextmanager
async def lifespan(_app: FastAPI):
    status = dr_model.load()
    print(f"[ai_service] {status}")
    yield


app = FastAPI(title="Retina-AI CNN service", version="1.0.0", lifespan=lifespan)


class PredictRequest(BaseModel):
    image: str


def _decode_image(data_url: str) -> Image.Image:
    if not _DATA_URL_RE.match(data_url or ""):
        raise HTTPException(status_code=400, detail="Image must be a base64 PNG/JPEG data URL")
    try:
        raw = base64.b64decode(data_url.split(",", 1)[1], validate=True)
    except (binascii.Error, ValueError) as exc:
        raise HTTPException(status_code=400, detail="Invalid base64 image data") from exc
    if len(raw) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image exceeds 25 MB limit")
    try:
        img = Image.open(io := __import__("io").BytesIO(raw))
        img.load()
    except (UnidentifiedImageError, OSError) as exc:
        raise HTTPException(status_code=400, detail="Decoded file is not a valid image") from exc
    return img


@app.get("/health")
def health() -> dict:
    return {
        "status": "ok",
        "model_loaded": dr_model.loaded,
        "model_version": dr_model.model_version(),
        "source": dr_model.source,
        "classes": dr_model.classes,
        "grad_cam_supported": dr_model.arch == "resnet50",
        "message": None if dr_model.loaded else (
            "No weights loaded - run download_model.py or train.py first"
        ),
    }


@app.post("/predict")
def predict(req: PredictRequest) -> dict:
    if not dr_model.loaded:
        raise HTTPException(
            status_code=503,
            detail="CNN weights not loaded. Run download_model.py or train.py, then restart.",
        )
    img = _decode_image(req.image)
    result = dr_model.predict(img)
    cam = dr_model.grad_cam(img)
    regions = attention_regions(cam["cam"]) if cam else []
    return {
        "grade": result["grade"],
        "grade_label": result["grade_label"],
        "confidence": result["confidence"],
        "probabilities": result["probabilities"],
        "lesions": regions,
        "evidence": (
            f"CNN classified the fundus image as {result['grade_label']} with "
            f"{result['confidence'] * 100:.0f}% confidence. Referable DR threshold: "
            f"grade >= 2 (Moderate NPDR)."
        ),
        "grad_cam_available": cam is not None,
        "grad_cam_image": cam["heatmap_png"] if cam else None,
        "model_version": dr_model.model_version(),
        "inference_ms": result["inference_ms"],
        "labels_reference": LABELS,
    }