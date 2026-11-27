#!/usr/bin/env python3
"""Render the tap cask using the checksum of an actual release asset."""
import argparse
from pathlib import Path
import os
import re
import tempfile

TEMPLATE = Path(__file__).resolve().parent.parent / "packaging/homebrew/mac-updater.rb.in"


def render(version: str, sha256: str) -> str:
    if not re.fullmatch(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", version):
        raise ValueError("Version must be X.Y.Z, without v, leading zeros or prerelease suffix")
    if not re.fullmatch(r"[0-9a-f]{64}", sha256):
        raise ValueError("SHA-256 must contain exactly 64 lowercase hexadecimal characters")
    return TEMPLATE.read_text(encoding="utf-8").replace("@VERSION@", version).replace("@SHA256@", sha256)


def update(output: Path, version: str, sha256: str) -> bool:
    content = render(version, sha256)
    if output.exists():
        existing = output.read_text(encoding="utf-8")
        match = re.search(r'^  version "([0-9]+\.[0-9]+\.[0-9]+)"$', existing, re.MULTILINE)
        digest = re.search(r'^  sha256 "([0-9a-f]{64})"$', existing, re.MULTILINE)
        if not match or not digest:
            raise ValueError("Existing cask version/checksum cannot be verified")
        previous = tuple(map(int, match[1].split(".")))
        current = tuple(map(int, version.split(".")))
        if current < previous:
            raise ValueError("Refusing a cask downgrade")
        if current == previous and digest[1] != sha256:
            raise ValueError("Same release version has a different checksum; publish a new version")
        if content == existing:
            return False
    output.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=".mac-updater-", dir=output.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
        os.chmod(temporary, 0o644)
        os.replace(temporary, output)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
    return True


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        changed = update(args.output, args.version, args.sha256)
    except (ValueError, OSError) as error:
        parser.error(str(error))
    print(f"{'Updated' if changed else 'Unchanged'}: {args.output}")


if __name__ == "__main__":
    main()
