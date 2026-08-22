"""Non-diagnostic image technical-quality checks.

These metrics are engineering heuristics, not a validated clinical quality model.  A
MATLAB quality adapter may replace this service after validation.
"""
from __future__ import annotations

import math
from io import BytesIO
from PIL import Image, ImageFilter, ImageStat


def assess_image_bytes(raw: bytes) -> dict:
    """Return reproducible technical image metrics and conservative recapture guidance."""
    image = Image.open(BytesIO(raw)).convert("L")
    width, height = image.size
    stat = ImageStat.Stat(image)
    mean = stat.mean[0]
    contrast = min(100.0, stat.var[0] ** 0.5 / 64 * 100)
    blurred = image.filter(ImageFilter.GaussianBlur(radius=2))
    detail = ImageStat.Stat(Image.eval(image, lambda x: x)).var[0] - ImageStat.Stat(blurred).var[0]
    focus = max(0.0, min(100.0, detail / 25 * 100))
    illumination = max(0.0, 100.0 - abs(mean - 128) / 128 * 100)
    # No retinal FOV detection is attempted here; image dimensions are only a capture proxy.
    fov = 100.0 if min(width, height) >= 512 else max(0.0, min(width, height) / 512 * 100)
    artifact = max(0.0, 100.0 - min(focus, contrast))
    score = round(0.35 * focus + 0.30 * illumination + 0.20 * contrast + 0.15 * fov, 1)
    if score < 45:
        status = "UNGRADABLE"; guidance = ["Maintain focus", "Improve illumination", "Center retina", "Reduce motion"]
    elif score < 70:
        status = "ENHANCEMENT_REQUIRED"; guidance = ["Improve illumination", "Avoid glare", "Maintain focus"]
    else:
        status = "GRADABLE"; guidance = []
    return {"qualityScore": score, "focusScore": round(focus, 1), "illuminationScore": round(illumination, 1), "fieldOfViewScore": round(fov, 1), "artifactScore": round(artifact, 1), "contrastScore": round(contrast, 1), "status": status, "recaptureGuidance": guidance, "is_validated_model": False, "notice": "Technical heuristic only; a validated MATLAB quality model is required for clinical use."}
