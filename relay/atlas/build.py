"""Build the hosted Atlas from a Godot capture directory and its manifest."""

import argparse
import concurrent.futures
import hashlib
import io
import json
from pathlib import Path
import re
import tempfile

from PIL import Image


RELAY = Path(__file__).resolve().parents[1]
CARD_KEY = re.compile(r"[A-Za-z0-9_]{1,100}", re.ASCII)


def prepare_art(key, captures, staged_art):
    filename = f"{key}.webp"
    original = (captures / filename).read_bytes()
    with Image.open(io.BytesIO(original)) as face:
        if face.format != "WEBP":
            raise ValueError(f"{filename} is not a WebP card face")
        face.thumbnail((184, 258), Image.Resampling.LANCZOS)
        thumbnail = io.BytesIO()
        face.save(thumbnail, format="WEBP", quality=79, method=4)
    thumb = thumbnail.getvalue()
    (staged_art / "thumb" / filename).write_bytes(thumb)
    (staged_art / "detail" / filename).write_bytes(original)
    return hashlib.sha256(original).digest() + hashlib.sha256(thumb).digest()


def build(captures, output):
    data = json.loads((captures / "manifest.json").read_text(encoding="utf-8"))
    keys = [card["key"] for card in data["cards"]]
    if not keys or any(not CARD_KEY.fullmatch(key) for key in keys):
        raise ValueError("The Atlas manifest contains an invalid card key")
    if len({key.lower() for key in keys}) != len(keys):
        raise ValueError("The Atlas manifest contains duplicate card keys")
    card_keys = set(keys)
    for deck in data["decks"]:
        if deck["total"] != 60 or deck["home"] not in card_keys or set(deck["cards"]) - card_keys:
            raise ValueError(f'Invalid preset deck {deck["name"]}')

    # The original spell names used by the Set Gaps audit.
    data["sources"] = {
        "nullifyCreature": "Nullify Creature Magic Other",
        "nullifyItem": "Nullify Item Magic",
    }
    art_dir = output / "atlas-art"
    art_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="siege-atlas-", dir=output.parent) as temporary:
        stage = Path(temporary)
        staged_art = stage / "art"
        for size in ("thumb", "detail"):
            (staged_art / size).mkdir(parents=True)

        version = hashlib.sha256()
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            for key, digest in zip(keys, pool.map(lambda key: prepare_art(key, captures, staged_art), keys)):
                version.update(key.encode("ascii") + b"\0" + digest)
        data["artVersion"] = version.hexdigest()[:16]
        destination = art_dir / data["artVersion"]
        if not destination.exists():
            staged_art.rename(destination)

        template = (RELAY / "atlas" / "template.html").read_text(encoding="utf-8")
        stylesheet = (RELAY / "wwwroot" / "index.html").read_text(encoding="utf-8")
        link = re.search(r'<link rel="stylesheet" href="/site\.css[^"]*">', stylesheet)
        if not link:
            raise ValueError("The homepage does not declare the shared portal stylesheet")
        payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
        page = (
            template.replace("__PORTAL_STYLES__", link[0])
            .replace("__PORTAL_HOME__", "/")
            .replace("__ATLAS_DATA__", payload)
        )
        staged_page = stage / "atlas.html"
        staged_page.write_text(page, encoding="utf-8", newline="\n")
        staged_page.replace(output / "atlas.html")
    print(f'{len(keys)} cards, {len(data["decks"])} presets, art version {data["artVersion"]}')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", type=Path, help="Directory containing manifest.json and one WebP per card")
    parser.add_argument("--output", type=Path, default=RELAY / "wwwroot", help="Relay web root")
    args = parser.parse_args()
    build(args.captures, args.output)
