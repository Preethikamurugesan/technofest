from io import BytesIO
from PIL import Image
from retina_api.services.quality import assess_image_bytes


def test_quality_returns_safe_contract():
    image = Image.new("RGB", (512, 512), "gray")
    buffer = BytesIO(); image.save(buffer, format="PNG")
    result = assess_image_bytes(buffer.getvalue())
    assert 0 <= result["qualityScore"] <= 100
    assert result["status"] in {"GRADABLE", "ENHANCEMENT_REQUIRED", "UNGRADABLE"}
    assert result["is_validated_model"] is False
