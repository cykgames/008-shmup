"""W6 polish gate for 008-shmup (test-first structural check).

Runs tools/w6_polish_test.tscn headless, writes the full output to a log file,
and fails on a non-zero exit code, any script/parse error, or a FAIL verdict.

Godot binary resolution: GODOT_BIN env var, else `godot` on PATH.
Usage: python tools/run_w6.py [path/to/W6_SHMUP_RED.log]
"""
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_LOG = ROOT / "build" / "w6_polish.log"


def main() -> int:
    godot = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not godot:
        print("ERROR: set GODOT_BIN to the Godot 4.7 console executable")
        return 2
    log = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_LOG
    log.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        godot, "--headless", "--path", str(ROOT),
        "res://tools/w6_polish_test.tscn",
        "--fixed-fps", "60", "--quit-after", "3000",
    ]
    print("RUN:", " ".join(cmd))
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    out = (p.stdout or "") + "\n" + (p.stderr or "")
    log.write_text(out, encoding="utf-8")
    lines = out.splitlines()
    checks = [l for l in lines if l.startswith(("W6CHK", "W6_METRICS"))]
    errors = [l for l in lines if "SCRIPT ERROR" in l or "Parse Error" in l]
    print("\n".join(checks))
    if errors:
        print("SCRIPT ERRORS:")
        print("\n".join(errors[:20]))
    verdict = [l for l in lines if l.startswith("W6_RESULT")]
    print("\n".join(verdict))
    print("LOG:", log)
    ok = (
        p.returncode == 0
        and not errors
        and any("verdict=PASS" in l for l in verdict)
    )
    print("W6_GATE:", "PASS" if ok else "FAIL", "(exit=%d)" % p.returncode)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
