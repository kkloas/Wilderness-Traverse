"""Build a per-user installer from a previously verified GP05 distribution ZIP."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import tempfile
import zipfile


HERE = Path(__file__).resolve().parent
DIST = HERE.parent / "dist"
GAME = "Wilderness-Traverse-GP05.exe"


def build():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("makensis", type=Path)
    parser.add_argument("zip_sha256", help="Expected SHA-256 of the published ZIP")
    parser.add_argument("version", help="Four numeric fields, e.g. 5.2026.1216.3")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    fields = args.version.split(".")
    if len(fields) != 4 or any(not s.isascii() or not s.isdigit() or int(s) > 65535 for s in fields):
        parser.error("Invalid Windows product version")
    output = args.output.resolve()
    if output.exists() or output.suffix.lower() != ".exe":
        parser.error("Choose a new output EXE")
    with (DIST / "Wilderness-Traverse-GP05-Win64.zip").open("rb") as archive:
        if hashlib.file_digest(archive, "sha256").hexdigest() != args.zip_sha256.lower():
            parser.error("The distribution ZIP does not match the approved version")
        archive.seek(0)
        with zipfile.ZipFile(archive) as source, tempfile.TemporaryDirectory(dir=output.parent) as tmp:
            if sorted(source.namelist()) != sorted([GAME, "CREDITS.txt", "PLAY.txt"]):
                parser.error("Unexpected distribution contents")
            for name in (GAME, "CREDITS.txt"):
                source.extract(name, tmp)
            instructions = source.read("PLAY.txt").decode("utf-8")
            old = "先把 ZIP 完整解压到一个文件夹, 再双击 Wilderness-Traverse-GP05.exe."
            if instructions.count(old) != 1:
                parser.error("Check startup instructions before publishing")
            new = '双击桌面或开始菜单的 "荒野穿越 - 秦岭六章", 也可直接运行 ' + GAME + "."
            (Path(tmp) / "PLAY.txt").write_bytes(instructions.replace(old, new).encode("utf-8"))
            subprocess.run([
                str(args.makensis.resolve()), "/V3", "/INPUTCHARSET", "UTF8",
                f"/DPAYLOAD={tmp}", f"/DPRODUCT_VERSION={args.version}",
                f"/DOUTPUT={output}", str(HERE / "setup.nsi"),
            ], check=True)
    with output.open("rb") as installed:
        print(output.name, output.stat().st_size, hashlib.file_digest(installed, "sha256").hexdigest())


if __name__ == "__main__":
    build()
