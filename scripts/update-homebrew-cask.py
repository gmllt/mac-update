#!/usr/bin/env python3
"""Render the tap cask using the checksum of an actual release asset."""
import argparse
import json
from pathlib import Path
import os
import re
import tempfile

TEMPLATE = Path(__file__).resolve().parent.parent / "packaging/homebrew/upmantle.rb.in"


def render(version: str, sha256: str) -> str:
    if not re.fullmatch(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", version):
        raise ValueError("Version must be X.Y.Z, without v, leading zeros or prerelease suffix")
    if not re.fullmatch(r"[0-9a-f]{64}", sha256):
        raise ValueError("SHA-256 must contain exactly 64 lowercase hexadecimal characters")
    return TEMPLATE.read_text(encoding="utf-8").replace("@VERSION@", version).replace("@SHA256@", sha256)


def update(output: Path, version: str, sha256: str) -> bool:
    content = render(version, sha256)
    previous_file = output
    if not output.exists() and output.name == "upmantle.rb" and output.with_name("mac-updater.rb").exists():
        previous_file = output.with_name("mac-updater.rb")
    if previous_file.exists():
        existing = previous_file.read_text(encoding="utf-8")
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
        if content == existing and output.exists():
            return False
    write_atomic(output, content)
    return True


def write_atomic(output: Path, content: str) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=".upmantle-", dir=output.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
        os.chmod(temporary, 0o644)
        os.replace(temporary, output)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def update_renames(output: Path) -> bool:
    existing = output.read_text(encoding="utf-8") if output.exists() else "{}"
    renames = json.loads(existing)
    if not isinstance(renames, dict) or not all(isinstance(k, str) and isinstance(v, str) for k, v in renames.items()):
        raise ValueError("Cask renames must be a string-to-string object")
    if renames.get("mac-updater") not in (None, "upmantle"):
        raise ValueError("Existing mac-updater rename points to another cask")
    if "upmantle" in renames:
        raise ValueError("Current cask token upmantle must not itself be a rename")
    for old, new in list(renames.items()):
        if new == "mac-updater":
            renames[old] = "upmantle"
    renames["mac-updater"] = "upmantle"
    content = json.dumps(renames, indent=2, sort_keys=True) + "\n"
    if content == existing:
        return False
    write_atomic(output, content)
    return True


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--renames-output", type=Path)
    args = parser.parse_args()
    try:
        changed = update(args.output, args.version, args.sha256)
        if args.renames_output:
            changed = update_renames(args.renames_output) or changed
    except (ValueError, OSError) as error:
        parser.error(str(error))
    print(f"{'Updated' if changed else 'Unchanged'}: {args.output}")


if __name__ == "__main__":
    main()
