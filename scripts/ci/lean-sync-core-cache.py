#!/usr/bin/env python3
"""Lets CI reuse the Lean sync core sources between builds.

scripts/prepare-lean-sync-core.py regenerates the SyncCore SwiftPM sources
(about 8 minutes) whenever its stamp doesn't match. On CI the stamp never
sticks: the generation leaves new untracked files in the package, so the
inputs it records afterwards differ from the ones it checked, and every
build generates everything again.

  key    prints a cache key over what the generation reads (the package's
         files without its generated output, the Lean driver, the runtime
         exports list and the preparation script) to GITHUB_OUTPUT.
  stamp  after the cached output has been restored for that key, writes the
         preparation script's own stamp for the files now on disk, so it
         sees them as up to date and skips the generation.
"""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import platform
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
PREPARE = ROOT / "scripts/prepare-lean-sync-core.py"
GENERATED_PARTS = {"SwiftPMGenerated", ".swiftpm-work", ".build", ".lake"}


def load_prepare():
    spec = importlib.util.spec_from_file_location("prepare_lean_sync_core", PREPARE)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def key(prepare):
    package = prepare.PACKAGE
    listing = subprocess.run(
        ["git", "-C", str(package), "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        capture_output=True,
        check=True,
    ).stdout
    names = sorted({os.fsdecode(name) for name in listing.split(b"\0") if name})
    hasher = hashlib.sha256()
    hasher.update(f"schema=1 arch={platform.machine()}\n".encode())
    for name in names:
        if GENERATED_PARTS.intersection(Path(name).parts):
            continue
        hasher.update(f"package:{name}={prepare.digest(package / name)}\n".encode())
    driver = prepare.UPSTREAM / "build-system/lean"
    for name, value in sorted(prepare.tree_digests(driver, driver).items()):
        hasher.update(f"driver:{name}={value}\n".encode())
    exports = prepare.UPSTREAM / "third-party/lean-runtime/runtime_lean_exports.txt"
    hasher.update(f"exports={prepare.digest(exports)}\n".encode())
    hasher.update(f"prepare={prepare.digest(PREPARE)}\n".encode())
    # Anything that can change the telegram-ios tree before the generation
    # runs: its commit and the scripts and patches applied on top of it.
    head = subprocess.run(["git", "-C", str(prepare.UPSTREAM), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    hasher.update(f"telegram-ios={head}\n".encode())
    extra = [ROOT / "scripts/prepare-telegram-ios.sh", ROOT / "scripts/telegram-ios-macos.patch", ROOT / "scripts/prepare-telegram-api.py"]
    extra += sorted((ROOT / "patches/telegram-ios").glob("*"))
    for path in extra:
        hasher.update(f"extra:{path.relative_to(ROOT)}={prepare.digest(path)}\n".encode())
    hasher.update(f"helper={prepare.digest(Path(__file__).resolve())}\n".encode())
    return "lean-sync-core-v1-" + hasher.hexdigest()[:24]


def stamp(prepare):
    toolchain = prepare.lean_toolchain()
    generated = prepare.outputs()
    if not generated:
        print("No restored Lean sync core output; the build generates it.")
        return
    prepare.STATE.mkdir(parents=True, exist_ok=True)
    state = {"inputs": prepare.inputs(toolchain), "outputs": generated}
    (prepare.STATE / "state.json").write_text(json.dumps(state, sort_keys=True) + "\n")
    print(f"Reusing {len(generated)} cached Lean sync core files.")


def main():
    prepare = load_prepare()
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "key":
        value = key(prepare)
        print(value)
        output = os.environ.get("GITHUB_OUTPUT")
        if output:
            with open(output, "a") as stream:
                stream.write(f"key={value}\n")
    elif command == "stamp":
        stamp(prepare)
    else:
        print("usage: lean-sync-core-cache.py key|stamp", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
