"""Headless smoke gate for 008-shmup.

Runs tools/headless_test.tscn (>=60s of scripted gameplay), writes
build/headless.log, and fails on any script error or score==0.

Godot binary resolution: GODOT_BIN env var, else `godot` on PATH.
Usage: python tools/run_smoke.py
"""
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main() -> int:
    godot = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not godot:
        print("ERROR: set GODOT_BIN to the Godot 4.7 console executable")
        return 2
    log = ROOT / "build" / "headless.log"
    log.parent.mkdir(exist_ok=True)
    cmd = [
        godot, "--headless", "--path", str(ROOT),
        "res://tools/headless_test.tscn",
        "--fixed-fps", "60", "--quit-after", "4200",
    ]
    print("RUN:", " ".join(cmd))
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    out = (p.stdout or "") + "\n" + (p.stderr or "")
    log.write_text(out, encoding="utf-8")
    lines = out.splitlines()
    evidence = [l for l in lines if l.startswith(("SMOKE_", "HUDREPORT"))]
    errors = [l for l in lines if "SCRIPT ERROR" in l or "Parse Error" in l]
    print("\n".join(evidence[-12:]))
    if errors:
        print("SCRIPT ERRORS:")
        print("\n".join(errors[:20]))
    ok = (
        p.returncode == 0
        and not errors
        and any("SMOKE_RESULT" in l and "verdict=PASS" in l for l in lines)
    )
    print("SMOKE_GATE:", "PASS" if ok else "FAIL",
          "(exit=%d, log=%s)" % (p.returncode, log))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())