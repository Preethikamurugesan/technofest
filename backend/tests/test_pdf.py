from retina_api.services.pdf import simple_pdf


def test_pdf_is_valid_pdf_container():
    output = simple_pdf(["AI-Assisted Screening Result"])
    assert output.startswith(b"%PDF-")
    assert output.endswith(b"%%EOF\n")
