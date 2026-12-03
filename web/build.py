"""Export the browser game with smaller card portraits and its native 3D scenes."""

import argparse
import gzip
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile

from PIL import Image


PROJECT = Path(__file__).resolve().parents[1]
CORE_ARENA = {
    "obsidian-span", "royal-hive", "frost-haven", "lost-light-halls", "green-mire", "drudge-fort",
    "dereth-graveyard", "defeat-cues", "elysa", "gaerlan", "guard", "rebel", "archer",
    "scout", "vanguard", "cinder", "inferno", "frost", "granite", "harbinger", "ice-golem",
    "sandstone_golem", "water_golem", "grave_jester", "rytheran_legend", "pyre_skeleton",
    "corrupted_dread", "wight_captain", "wight_blade_sorcerer", "corrupted_pyre_oak", "deathtail",
    "grave_rat", "chicken", "rytherans_apprentice", "spectral_archer", "olthoi_worker", "olthoi_soldier",
    "card-item-ornate_bone_key", "mayor_of_frost_haven", "young_olthoi_queen", "guardian_lost_light",
    "desert_phyntos_swarm", "mu_miyah_channeller",
    "sparring_golem", "invading_copper_cog_squire", "invading_iron_blade_phalanx",
    "wood_golem", "small_obsidian_golem", "copper_cog_craftsmaster",
    "card-item-forge_sanctum_maul",
    "card-item-health_draught", "card-item-strong_dispel_potion", "card-item-forge_kaytin_refit", "card-item-ground_chorizite",
    "plate_armoredillo", "hoary_mattekar", "dire_champion_monouga", "burun_ruuk_adherent", "burun_ruuk_shaman",
}


def core_native(name):
    return name in CORE_ARENA or name.startswith(("menhir-", "audio-", "drudge_", "card-item-jester_"))


def copy_project(stage):
    shutil.copytree(PROJECT, stage, ignore=shutil.ignore_patterns(
        ".git", ".godot", "build", "exports", "relay", "updater", "web",
    ))
    for portrait in (stage / "assets").glob("card-*.png"):
        with Image.open(portrait) as source:
            if source.width <= 384 and source.height <= 288:
                continue
            card = source.copy()
        card.thumbnail((384, 288), Image.Resampling.LANCZOS)
        card.save(portrait, optimize=True)


def build(godot, output, scratch):
    output.mkdir(parents=True, exist_ok=True)
    if scratch:
        scratch.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="siege-web-", dir=scratch) as temporary:
        project = Path(temporary) / "project"
        copy_project(project)
        command = [str(godot), "--headless", "--path", str(project)]
        with (output.parent / "web-build.log").open("wb") as log:
            extra = [
                model for model in (project / "assets/arena").glob("*.res")
                if not core_native(model.stem) and model.stem not in {"terrain", "ray-generation", "ray-hit", "ray-miss"}
            ]
            index = Path(temporary) / "native-list.txt"
            index.write_text("\n".join(model.as_posix() for model in extra), encoding="utf-8", newline="\n")
            subprocess.run(command + ["--script", str(PROJECT / "web/pack_native.gd"), "--",
                                       str(output / "native-art.pck"), str(index)],
                           stdout=log, stderr=subprocess.STDOUT, check=True)
            for model in extra:
                model.unlink()
            subprocess.run(command + ["--editor", "--import"], stdout=log, stderr=subprocess.STDOUT, check=True)
            subprocess.run(command + ["--export-release", "Web", str(output / "index.html")],
                           stdout=log, stderr=subprocess.STDOUT, check=True)
    for script in ("native-art.js", "boot-cache.js", "cache-worker.js"):
        shutil.copyfile(PROJECT / "web" / script, output / script)
    page = output / "index.html"
    shell = page.read_text(encoding="utf-8")
    digest = hashlib.sha256()
    for asset in sorted(output.iterdir()):
        if not asset.is_file() or asset.suffix in {".gz", ".txt"}:
            continue
        with asset.open("rb") as source:
            digest.update(hashlib.file_digest(source, "sha256").digest())
    version = digest.hexdigest()[:20]
    (output / "build-version.txt").write_text(version, encoding="ascii")
    shell = shell.replace("<head>", f'<head>\n<base href="/play/build/{version}/">', 1)
    shell = shell.replace('<script src="index.js">', '<script src="boot-cache.js"></script>\n<script src="index.js">', 1)
    shell = shell.replace("engine.startGame({", f'SiegeBootCache.prepare("{version}").then(() => engine.startGame({{', 1)
    shell = shell.replace("}).then(() => {\n\t\t\tsetStatusMode('hidden');", "})).then(() => {\n\t\t\tsetStatusMode('hidden');", 1)
    page.write_text(shell.replace("</body>", '<script src="native-art.js"></script>\n</body>'), encoding="utf-8")
    for name in ("index.wasm", "index.pck"):
        asset = output / name
        with asset.open("rb") as source, gzip.open(asset.with_suffix(asset.suffix + ".gz"), "wb", compresslevel=3) as encoded:
            shutil.copyfileobj(source, encoded)
        print(f"{name}  {asset.stat().st_size:,} bytes", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--scratch", type=Path)
    args = parser.parse_args()
    build(args.godot.resolve(), args.output.resolve(), args.scratch.resolve() if args.scratch else None)
