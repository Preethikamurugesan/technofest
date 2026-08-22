"""Small dependency-free PDF generator for structured screening reports."""
from __future__ import annotations


def simple_pdf(lines: list[str]) -> bytes:
    """Produce a minimal text PDF; output contains no image or internal storage paths."""
    escaped = [line.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")[:120] for line in lines]
    commands = ["BT", "/F1 11 Tf", "50 780 Td"]
    for index, line in enumerate(escaped):
        if index: commands.append("0 -16 Td")
        commands.append(f"({line}) Tj")
    commands.append("ET")
    content = "\n".join(commands).encode("latin-1", "replace")
    objects = [b"<< /Type /Catalog /Pages 2 0 R >>", b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>", b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>", b"<< /Length " + str(len(content)).encode() + b" >>\nstream\n" + content + b"\nendstream", b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>"]
    out = bytearray(b"%PDF-1.4\n"); positions = [0]
    for number, obj in enumerate(objects, 1):
        positions.append(len(out)); out.extend(f"{number} 0 obj\n".encode()); out.extend(obj); out.extend(b"\nendobj\n")
    xref = len(out); out.extend(f"xref\n0 {len(objects)+1}\n0000000000 65535 f \n".encode())
    for pos in positions[1:]: out.extend(f"{pos:010d} 00000 n \n".encode())
    out.extend(f"trailer\n<< /Size {len(objects)+1} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode())
    return bytes(out)
