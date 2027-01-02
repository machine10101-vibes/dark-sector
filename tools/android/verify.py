"""Publish or independently reconstruct a Dark Sector APK. No signing files here."""
import hashlib
import json
import re
import sys
from pathlib import Path

APP = "online.darksector.ashenreach"
CHUNK = 4 * 1024 * 1024


def stage(root, package, version, code):
    digest = hashlib.sha256(package.read_bytes()).hexdigest()
    folder = root / "android" / digest
    folder.mkdir(parents=True, exist_ok=True)
    count = 0
    with package.open("rb") as src:
        while data := src.read(CHUNK):
            (folder / f"{count}.bin").write_bytes(data)
            count += 1
    info = dict(package=APP, version=version, code=int(code), size=package.stat().st_size,
                sha256=digest, parts=count)
    (root / "android.json").write_text(json.dumps(info, indent=2) + "\n")


def verify(root, output):
    info = json.loads((root / "android.json").read_text())
    digest = info["sha256"]
    if (info["package"] != APP or not re.fullmatch("[a-f0-9]{64}", digest)
            or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", info["version"])
            or not 1 <= info["parts"] <= 256):
        raise ValueError("Invalid channel")
    checksum = hashlib.sha256()
    with output.open("wb") as out:
        for index in range(info["parts"]):
            data = (root / "android" / digest / f"{index}.bin").read_bytes()
            checksum.update(data)
            out.write(data)
    if checksum.hexdigest() != digest or output.stat().st_size != info["size"]:
        output.unlink()
        raise ValueError("APK payload mismatch")
    print("Verified", output, digest)


if __name__ == "__main__":
    root, apk = map(Path, sys.argv[1:3])
    if len(sys.argv) == 5:
        stage(root, apk, *sys.argv[3:])
    else:
        verify(root, apk)
