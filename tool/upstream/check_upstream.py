#!/usr/bin/env python3
"""Shows what changed in the original since the commit this port is based on.

Works on a copy of the original that you already have on disk. It never
goes online and never changes that copy.

  python3 tool/upstream/check_upstream.py ~/src/MaterialGlass-Flutter
  python3 tool/upstream/check_upstream.py ~/src/MaterialGlass-Flutter --accept

--accept records the copy's commit and file hashes as the new base, and
refreshes the shader snapshot. Run it once the changes are ported.
"""
import argparse
import hashlib
import json
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
LOCK = HERE / "upstream.json"
JAVA = "app/src/main/java/dev/supergooey/materialglass"
WATCHED = ("glass", "components")
SHADER = f"{JAVA}/glass/GlassShader.kt"


def digest(path: pathlib.Path) -> str:
    # Line endings don't count as a change.
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", type=pathlib.Path)
    parser.add_argument("--accept", action="store_true")
    args = parser.parse_args()
    if not (args.source / SHADER).is_file():
        sys.exit(f"{args.source} doesn't look like MaterialGlass: no {SHADER}")
    commit = subprocess.run(["git", "-C", str(args.source), "rev-parse", "HEAD"],
                            capture_output=True, text=True, check=True).stdout.strip()
    lock = json.loads(LOCK.read_text())
    known = {f["path"]: f for f in lock["files"]}
    found = {}
    for folder in WATCHED:
        for path in sorted((args.source / JAVA / folder).glob("*.kt")):
            found[path.relative_to(args.source).as_posix()] = digest(path)
    found["LICENSE"] = digest(args.source / "LICENSE")

    print(f"Ported from {lock['commit'][:7]}, comparing with {commit[:7]}")
    changed = [p for p in found if p in known and known[p]["sha256"] != found[p]]
    added = [p for p in found if p not in known]
    gone = [p for p in known if p not in found]
    for label, paths in (("changed", changed), ("new", added), ("removed", gone)):
        for path in paths:
            ports = known.get(path, {}).get("ported_to") or ["not ported yet"]
            print(f"  {label:8s}{path.removeprefix(JAVA + '/')}  ->  {', '.join(ports)}")
    if not (changed or added or gone):
        print("  nothing to port")
    if args.accept:
        lock["commit"] = commit
        lock["files"] = [{"path": p, "sha256": h,
                          "ported_to": known.get(p, {}).get("ported_to", [])}
                         for p, h in found.items()]
        LOCK.write_text(json.dumps(lock, indent=2) + "\n")
        text = (args.source / SHADER).read_bytes().replace(b"\r\n", b"\n")
        (HERE / "snapshot/GlassShader.kt").write_bytes(text)
        (HERE / "snapshot/LICENSE").write_bytes((args.source / "LICENSE").read_bytes())
        print("Recorded as the new base. Next: port_shader.py, then compare_shader.py.")
    elif changed or added or gone:
        sys.exit(1)


if __name__ == "__main__":
    main()
