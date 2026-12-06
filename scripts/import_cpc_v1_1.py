#!/usr/bin/env python3
"""Download and normalize the official UN CPC Version 1.1 structure.

Run from the repository root:
    python3 scripts/import_cpc_v1_1.py

The script writes the complete goods-and-services hierarchy to
assets/data/cpc_v1_1_full.json. It uses only Python's standard library.
"""
import csv
import io
import json
import urllib.request
from pathlib import Path

SOURCE = (
    "https://unstats.un.org/unsd/classifications/Econ/Download/"
    "In%20Text/CPC_V1_1_english_structure.txt"
)
OUTPUT = Path("assets/data/cpc_v1_1_full.json")


def main():
    request = urllib.request.Request(
        SOURCE, headers={"User-Agent": "Sales-Tax-Services-CPC-import/1.0"}
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        source_text = response.read().decode("utf-8-sig")

    reader = csv.DictReader(io.StringIO(source_text))
    if reader.fieldnames != ["Code", "Description"]:
        raise SystemExit(f"Unexpected CPC columns: {reader.fieldnames!r}")

    raw = []
    seen = set()
    for row in reader:
        code = (row.get("Code") or "").strip()
        description = (row.get("Description") or "").strip()
        if not code or not description:
            continue
        if not code.isdigit() or not 1 <= len(code) <= 5:
            raise SystemExit(f"Invalid CPC code in source: {code!r}")
        if code in seen:
            raise SystemExit(f"Duplicate CPC code in source: {code}")
        seen.add(code)
        raw.append((code, description))

    if len(raw) < 3000:
        raise SystemExit(f"Refusing incomplete download: only {len(raw)} rows")

    codes = {code for code, _ in raw}
    entries = []
    for code, description in raw:
        parent = next(
            (code[:size] for size in range(len(code) - 1, 0, -1)
             if code[:size] in codes),
            None,
        )
        entries.append({
            "code": code,
            "description": description,
            "level": len(code),
            "parentCode": parent,
            "kind": "service" if code[0] in "56789" else "goods",
        })

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(
        json.dumps({
            "classification": "United Nations Central Product Classification",
            "version": "1.1",
            "source": SOURCE,
            "entries": entries,
        }, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    print(f"Imported {len(entries)} CPC 1.1 entries to {OUTPUT}")


if __name__ == "__main__":
    main()
