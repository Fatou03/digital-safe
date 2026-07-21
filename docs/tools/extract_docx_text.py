"""Extract rough text from a .docx for analysis (no external deps)."""
import re
import sys
import zipfile
from pathlib import Path

def main():
    docx = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if not docx or not docx.is_file():
        print("Usage: extract_docx_text.py <file.docx>", file=sys.stderr)
        sys.exit(1)
    with zipfile.ZipFile(docx, "r") as z:
        xml = z.read("word/document.xml").decode("utf-8", errors="replace")
    text = re.sub(r"<w:tab[^>]*/>", "\t", xml)
    text = re.sub(r"<w:br[^>]*/>", "\n", text)
    text = re.sub(r"<[^>]+>", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    if out:
        out.write_text(text, encoding="utf-8")
        print(f"Wrote {len(text)} chars to {out}")
    else:
        print(text[:25000])

if __name__ == "__main__":
    main()
