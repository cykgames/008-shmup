"""W6 polish gate runner for 008-shmup.

Runs tools/w6_polish_test.tscn headless, writes build/w6_polish.log, and fails
on any script error, any W6CHK FAIL, or too few checks.

Usage:
    python tools/run_w6.py            # summary (failures + metrics only)
    python tools/run_w6.py --full     # also echo every W6CHK line
    python tools/run_w6.py --repeat 3 # determinism: run N times, require the
                                      # same check count and the same
                                      # W6_DETERMINISM metrics each time

Godot binary resolution: GODOT_BIN env var, else `godot` on PATH.
"""
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
EVIDENCE_PREFIXES = ("W6CHK", "W6_METRICS", "W6_RESULT", "W6_DETERMINISM", "W6_ABORT")


def _import(godot: str) -> None:
    # Refresh the imported-texture cache. Without this, `load()` on a PNG whose
    # bytes changed still returns the previously imported .ctex, so the enemy
    # silhouette checks measured the OLD art and reported a false result.
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--import"],
                   capture_output=True, text=True, timeout=300)


def _run_once(godot: str, log: pathlib.Path):
    cmd = [
        godot, "--headless", "--path", str(ROOT),
        "res://tools/w6_polish_test.tscn",
        "--fixed-fps", "60", "--quit-after", "3000",
    ]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    out = (p.stdout or "") + "\n" + (p.stderr or "")
    log.parent.mkdir(exist_ok=True)
    log.write_text(out, encoding="utf-8")
    return p.returncode, out.splitlines()


def _verdict(lines):
    errors = [l for l in lines if "SCRIPT ERROR" in l or "Parse Error" in l]
    checks = [l for l in lines if l.startswith("W6CHK")]
    fails = [l for l in checks if " FAIL " in l]
    results = [l for l in lines if l.startswith("W6_RESULT")]
    determinism = [l for l in lines if l.startswith("W6_DETERMINISM")]
    ok = (
        bool(results)
        and "verdict=PASS" in results[-1]
        and not errors
        and not fails
        and len(checks) >= 101
    )
    return ok, errors, checks, fails, results, determinism


def main() -> int:
    args = sys.argv[1:]
    full = "--full" in args
    repeat = 1
    if "--repeat" in args:
        repeat = int(args[args.index("--repeat") + 1])
    godot = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not godot:
        print("ERROR: set GODOT_BIN to the Godot 4.7 console executable")
        return 2
    log = ROOT / "build" / "w6_polish.log"
    _import(godot)

    signatures = []
    all_ok = True
    for run in range(repeat):
        rc, lines = _run_once(godot, log if repeat == 1 else
                              log.with_name("w6_polish_run%d.log" % (run + 1)))
        ok, errors, checks, fails, results, determinism = _verdict(lines)
        all_ok = all_ok and ok
        tag = "" if repeat == 1 else " [run %d/%d]" % (run + 1, repeat)
        print("RUN: godot --headless res://tools/w6_polish_test.tscn%s" % tag)
        if full:
            for l in lines:
                if l.startswith(EVIDENCE_PREFIXES):
                    print(l)
        else:
            for l in fails:
                print(l)
            for l in lines:
                if l.startswith(("W6_METRICS", "W6_DETERMINISM", "W6_ABORT")):
                    print(l)
        for l in results:
            print(l)
        if errors:
            print("SCRIPT ERRORS:")
            for l in errors[:20]:
                print(" ", l)
        print("W6_SUMMARY%s checks=%d fail=%d script_errors=%d exit=%d verdict=%s"
              % (tag, len(checks), len(fails), len(errors), rc,
                 "PASS" if ok else "FAIL"))
        if determinism:
            signatures.append(determinism[-1])

    if repeat > 1:
        same = len(set(signatures)) <= 1
        print("W6_DETERMINISM_GATE runs=%d distinct_metric_signatures=%d verdict=%s"
              % (repeat, len(set(signatures)), "PASS" if same else "FAIL"))
        for s in signatures:
            print("  ", s)
        all_ok = all_ok and same

    print("W6_GATE:", "PASS" if all_ok else "FAIL", "(log=%s)" % log)
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
