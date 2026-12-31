#!/usr/bin/env python3
"""Verificacion reproducible de GTA3-PILOT.

Ejecuta, en este orden:
  1. la auditoria estatica (tools/audit.py);
  2. la importacion headless de recursos de Godot (--import);
  3. las seis suites de pruebas headless, exigiendo el numero exacto de
     comprobaciones aprobadas de la linea base.

Uso:
    python tools/verify.py --godot "C:\\ruta\\Godot_v4.8-stable_win64_console.exe"
    python tools/verify.py --godot godot --out-dir artifacts/verify
    python tools/verify.py --godot godot --skip-import --timeout 600

Codigos de salida: 0 = todo correcto, 1 = fallo de auditoria/importacion/pruebas,
2 = no se encontro Godot.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"

# (script, comprobaciones esperadas). Cambiar estas cifras solo si se anaden o
# quitan comprobaciones de forma intencionada y se actualiza AUDIT.md.
SUITES = [
    ("tests/test_weapons_inventory.gd", 41),
    ("tests/test_alpha_gameplay.gd", 40),
    ("tests/test_spawn_protection.gd", 16),
    ("tests/test_characters_rig.gd", 31),
    ("tests/test_audio_phase21.gd", 22),
    ("tests/test_gameplay_upgrade.gd", 32),
]
EXPECTED_TOTAL = sum(expected for _, expected in SUITES)

ANSI_RE = re.compile(r"\x1b\[[0-9;]*m")


def configure_stdout() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(errors="replace")
        except Exception:
            pass


def git_info() -> dict:
    info = {"head": "", "branch": "", "status_tracked": ""}
    try:
        info["head"] = subprocess.run(
            ["git", "-C", str(ROOT), "rev-parse", "HEAD"],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
        ).stdout.strip()
        info["branch"] = subprocess.run(
            ["git", "-C", str(ROOT), "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
        ).stdout.strip()
        info["status_tracked"] = subprocess.run(
            ["git", "-C", str(ROOT), "status", "--porcelain", "--untracked-files=no"],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
        ).stdout.strip()
    except Exception:
        pass
    return info


def decode(data: bytes) -> str:
    return ANSI_RE.sub("", (data or b"").decode("utf-8", errors="replace"))


def write_text(path: Path | None, text: str) -> None:
    if path is None:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def write_bytes(path: Path | None, data: bytes) -> None:
    if path is None:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def parse_suite(text: str) -> tuple[int, int, int] | None:
    """Devuelve (passes, total, fails) o None si no hay linea de resultado."""
    match = re.search(r"RESULTADO:\s*(\d+)\s*/\s*(\d+)", text)
    if match:
        passes, total = int(match.group(1)), int(match.group(2))
        return passes, total, max(0, total - passes)
    match = re.search(r"RESULT\s+passes=(\d+)\s+fails=(\d+)", text)
    if match:
        passes, fails = int(match.group(1)), int(match.group(2))
        return passes, passes + fails, fails
    return None


def engine_diagnostics(text: str) -> list[str]:
    seen: list[str] = []
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith(("ERROR:", "WARNING:", "SCRIPT ERROR:")):
            if stripped not in seen:
                seen.append(stripped)
    return seen


def run_command(
    cmd: list[str],
    timeout: int,
    log_stdout: Path | None,
    log_stderr: Path | None,
) -> dict:
    started = time.monotonic()
    result = {"cmd": cmd, "returncode": None, "timed_out": False}
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(ROOT),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
            check=False,
        )
        stdout_bytes, stderr_bytes = proc.stdout, proc.stderr
        result["returncode"] = proc.returncode
    except subprocess.TimeoutExpired as exc:
        stdout_bytes = exc.stdout or b""
        stderr_bytes = exc.stderr or b""
        result["timed_out"] = True
    except OSError as exc:
        result["error"] = str(exc)
        stdout_bytes, stderr_bytes = b"", b""
    result["duration_s"] = round(time.monotonic() - started, 2)
    write_bytes(log_stdout, stdout_bytes)
    write_bytes(log_stderr, stderr_bytes)
    result["stdout"] = decode(stdout_bytes)
    result["stderr"] = decode(stderr_bytes)
    return result


def resolve_godot(value: str | None) -> str | None:
    candidates: list[str] = []
    if value:
        candidates.append(value)
    env_value = os.environ.get("GODOT_BIN")
    if env_value:
        candidates.append(env_value)
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            candidates.append(found)
    for candidate in candidates:
        if os.path.sep in candidate or (os.path.altsep and os.path.altsep in candidate):
            path = Path(candidate).expanduser()
            if path.is_file():
                return str(path)
        else:
            found = shutil.which(candidate)
            if found:
                return found
    return None


def main(argv: list[str] | None = None) -> int:
    configure_stdout()
    parser = argparse.ArgumentParser(description="Verificacion reproducible de GTA3-PILOT")
    parser.add_argument("--godot", help="ruta o nombre del ejecutable de Godot 4.8")
    parser.add_argument(
        "--out-dir",
        help="directorio donde guardar logs e informes JSON (se crea si no existe)",
    )
    parser.add_argument("--timeout", type=int, default=300,
                        help="timeout en segundos por paso (por defecto 300)")
    parser.add_argument("--skip-import", action="store_true",
                        help="omite la importacion headless (si ya se ejecuto antes)")
    args = parser.parse_args(argv)

    out_dir = Path(args.out_dir).resolve() if args.out_dir else None
    if out_dir is not None:
        out_dir.mkdir(parents=True, exist_ok=True)

    godot = resolve_godot(args.godot)
    if godot is None:
        print("ERROR: no se encontro Godot. Pasa --godot <ruta>, define GODOT_BIN "
              "o ten disponible 'godot' en el PATH.")
        return 2

    report: dict = {
        "schema": 1,
        "tool": "tools/verify.py",
        "timestamp_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "git": git_info(),
        "godot": {"path": godot, "version": "", "headless": True},
        "expected_total": EXPECTED_TOTAL,
        "steps": {},
        "ok": False,
    }

    # 1. Auditoria estatica ------------------------------------------------
    audit_json = out_dir / "audit_report.json" if out_dir else None
    audit_cmd = [sys.executable, str(TOOLS / "audit.py")]
    if audit_json is not None:
        audit_cmd += ["--json", str(audit_json)]
    audit = run_command(
        audit_cmd,
        args.timeout,
        out_dir / "audit.txt" if out_dir else None,
        out_dir / "audit.stderr.txt" if out_dir else None,
    )
    audit_ok = audit.get("returncode") == 0 and not audit.get("timed_out")
    report["steps"]["audit"] = {
        "ok": audit_ok,
        "returncode": audit.get("returncode"),
        "duration_s": audit.get("duration_s"),
        "log": "audit.txt" if out_dir else None,
    }
    print("== 1. Auditoria estatica ==")
    print(audit["stdout"].rstrip())
    if audit["stderr"].strip():
        print(audit["stderr"].rstrip())
    print(f"[{'OK' if audit_ok else 'FAIL'}] auditoria estatica")

    # Version de Godot -----------------------------------------------------
    version = run_command([godot, "--version"], 60, None, None)
    report["godot"]["version"] = (version.get("stdout") or "").strip().splitlines()[0] if (version.get("stdout") or "").strip() else ""
    print(f"Godot: {report['godot']['version'] or '?'} ({godot})")

    overall_ok = True
    fatal_import = False

    # 2. Importacion headless ---------------------------------------------
    if args.skip_import:
        report["steps"]["import"] = {
            "ok": True, "skipped": True, "returncode": 0, "duration_s": 0.0}
        print("== 2. Importacion headless: OMITIDA (--skip-import) ==")
    else:
        print("== 2. Importacion headless ==")
        imp = run_command(
            [godot, "--headless", "--path", str(ROOT), "--import"],
            args.timeout,
            out_dir / "import.txt" if out_dir else None,
            out_dir / "import.stderr.txt" if out_dir else None,
        )
        imp_ok = imp.get("returncode") == 0 and not imp.get("timed_out")
        report["steps"]["import"] = {
            "ok": imp_ok,
            "returncode": imp.get("returncode"),
            "timed_out": imp.get("timed_out"),
            "duration_s": imp.get("duration_s"),
            "log": "import.txt" if out_dir else None,
            "stderr_log": "import.stderr.txt" if out_dir else None,
            "engine_diagnostics": engine_diagnostics(imp["stdout"] + "\n" + imp["stderr"]),
        }
        if not imp_ok:
            fatal_import = True
            overall_ok = False
            print(imp["stdout"][-1500:].rstrip())
            print(imp["stderr"][-1500:].rstrip())
        print(f"[{'OK' if imp_ok else 'FAIL'}] importacion "
              f"(exit={imp.get('returncode')}, {imp.get('duration_s')} s)")

    # 3. Suites de pruebas -------------------------------------------------
    print("== 3. Pruebas headless ==")
    suite_reports: list[dict] = []
    if fatal_import:
        print("[SKIP] pruebas omitidas porque fallo la importacion")
    else:
        for script, expected in SUITES:
            stem = Path(script).stem
            print(f"-- {script} (esperadas {expected})")
            run = run_command(
                [godot, "--headless", "--path", str(ROOT), "--script", f"res://{script}"],
                args.timeout,
                out_dir / f"{stem}.txt" if out_dir else None,
                out_dir / f"{stem}.stderr.txt" if out_dir else None,
            )
            combined = run["stdout"] + "\n" + run["stderr"]
            parsed = parse_suite(combined)
            diag = engine_diagnostics(combined)
            if parsed is None:
                passes, total, fails = 0, 0, 0
            else:
                passes, total, fails = parsed
            ok = (
                run.get("returncode") == 0
                and not run.get("timed_out")
                and parsed is not None
                and fails == 0
                and passes == expected
                and total == expected
            )
            entry = {
                "script": script,
                "expected": expected,
                "passes": passes,
                "total": total,
                "fails": fails,
                "returncode": run.get("returncode"),
                "timed_out": run.get("timed_out"),
                "duration_s": run.get("duration_s"),
                "ok": ok,
                "log": f"{stem}.txt" if out_dir else None,
                "stderr_log": f"{stem}.stderr.txt" if out_dir else None,
                "engine_diagnostics": diag,
            }
            suite_reports.append(entry)
            if not ok:
                overall_ok = False
                tail = "\n".join(combined.splitlines()[-25:])
                print(tail)
            print(
                f"[{'OK' if ok else 'FAIL'}] {script}: {passes}/{total} "
                f"(exit={run.get('returncode')}, {run.get('duration_s')} s)"
            )
            if diag:
                print("     diagnosticos del motor (no cambian el veredicto por si solos): "
                      + " | ".join(diag[:3]))

    report["steps"]["suites"] = suite_reports
    if suite_reports:
        report["observed_total"] = sum(s["passes"] for s in suite_reports)
    else:
        report["observed_total"] = 0
    overall_ok = overall_ok and audit_ok and len(suite_reports) == len(SUITES)
    report["ok"] = overall_ok

    passed_suites = sum(1 for s in suite_reports if s["ok"])
    verdict = "PASS" if overall_ok else "FAIL"
    audit_label = "OK" if audit_ok else "FALLIDA"
    print(
        f"RESULTADO VERIFICACION: {verdict} - {report['observed_total']}/{EXPECTED_TOTAL} "
        f"comprobaciones en {passed_suites}/{len(SUITES)} suites, auditoria {audit_label}"
    )

    if out_dir is not None:
        report_path = out_dir / "verify_report.json"
        write_text(report_path, json.dumps(report, indent=2, ensure_ascii=False) + "\n")
        print(f"Informe JSON: {report_path}")

    return 0 if overall_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
