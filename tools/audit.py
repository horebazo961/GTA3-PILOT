#!/usr/bin/env python3
"""Auditoria estatica y de procedencia de GTA3-PILOT.

Uso:
    python tools/audit.py
    python tools/audit.py --json docs/reports/evidence/audit/audit_report.json
    python tools/audit.py --update-manifest

Comprueba, sin necesitar Godot:
  - higiene del arbol versionado (sin binarios de build, secretos ni artefactos);
  - manifiesto SHA-256 de todos los archivos versionados bajo assets/;
  - presencia de licencias y de cada .glb de assets/visual/ en LICENSES.md;
  - referencias res:// de scripts y escenas;
  - contratos de los sistemas de juego que no deben desaparecer;
  - sintaxis de los scripts Python versionados.

Codigos de salida: 0 = sin fallos, 1 = algun fallo, 2 = error de uso/entorno.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "docs" / "audit" / "asset_manifest.json"

ALLOWED_LICENSES = {"CC0-1.0", "MIT"}
MAX_TRACKED_BYTES = 20 * 1024 * 1024  # 20 MiB

TEXT_SUFFIXES = {
    ".gd", ".py", ".md", ".txt", ".json", ".jsonc", ".tscn", ".tres",
    ".godot", ".cfg", ".yml", ".yaml", ".sh", ".ps1", ".csv", ".patch",
    ".gitignore", ".gdignore",
}
FORBIDDEN_TRACKED_SUFFIXES = (
    ".exe", ".pck", ".dll", ".so", ".dylib", ".apk", ".aab", ".zip",
    ".7z", ".tar.gz", ".tgz", ".msi", ".pdb",
)
FORBIDDEN_DIRS = ("dist/", "build/", ".godot/", "artifacts/")
FORBIDDEN_ASSET_TOKENS = ("gta", "rockstar", "take2", "take-two", "rstar", "grand_theft")

# Grupos de procedencia del manifiesto. El prefijo mas especifico se resuelve
# primero; todo archivo versionado bajo assets/ debe caer en un grupo.
MANIFEST_GROUPS = [
    {
        "prefix": "assets/animations/",
        "pack": "Quaternius Universal Animation Library (UAL1)",
        "author": "Quaternius",
        "license": "CC0-1.0",
        "source": "https://quaternius.com",
    },
    {
        "prefix": "assets/characters/",
        "pack": "Quaternius Universal Base Characters, Modular Character Outfits (Fantasy), peinados y texturas; rigs combinados con tools/merge_quaternius_characters.py",
        "author": "Quaternius",
        "license": "CC0-1.0",
        "source": "https://quaternius.com",
    },
    {
        "prefix": "assets/visual/",
        "pack": "Packs CC0 de Quaternius y Kenney empaquetados por Touhid-HZ/shooter-asset-library",
        "author": "Quaternius / Kenney",
        "license": "CC0-1.0",
        "source": "https://github.com/Touhid-HZ/shooter-asset-library",
    },
    {
        "prefix": "assets/audio/",
        "pack": "Solo .gitkeep; el audio del juego es procedural (systems/combat/audio_manager.gd)",
        "author": "GTA3-PILOT contributors",
        "license": "MIT",
        "source": "repositorio local",
    },
    {
        "prefix": "assets/materials/",
        "pack": "Solo .gitkeep; materiales creados en codigo",
        "author": "GTA3-PILOT contributors",
        "license": "MIT",
        "source": "repositorio local",
    },
    {
        "prefix": "assets/meshes/",
        "pack": "Solo .gitkeep; mallas creadas en codigo o en assets/visual",
        "author": "GTA3-PILOT contributors",
        "license": "MIT",
        "source": "repositorio local",
    },
    {
        "prefix": "assets/textures/",
        "pack": "Solo .gitkeep; texturas propias del proyecto o de assets/",
        "author": "GTA3-PILOT contributors",
        "license": "MIT",
        "source": "repositorio local",
    },
]

REQUIRED_LICENSE_FILES = [
    "LICENSE",
    "assets/visual/LICENSES.md",
    "docs/resources_licenses.md",
    "assets/characters/quaternius/licenses/LICENSE_UniversalBaseCharacters.txt",
    "assets/characters/quaternius/licenses/LICENSE_ModularCharacterOutfitsFantasy.txt",
    "assets/animations/quaternius/LICENSE_UniversalAnimationLibrary.txt",
]

REQUIRED_AUDIT_FILES = [
    "AUDIT.md",
    "docs/audit/asset_manifest.json",
    "tools/audit.py",
    "tools/verify.py",
    ".github/workflows/ci.yml",
]

EXPECTED_TEST_SUITES = [
    "tests/test_weapons_inventory.gd",
    "tests/test_alpha_gameplay.gd",
    "tests/test_spawn_protection.gd",
    "tests/test_characters_rig.gd",
    "tests/test_audio_phase21.gd",
    "tests/test_gameplay_upgrade.gd",
]

# Contratos estaticos minimos de los sistemas jugables. Los cambios de logica
# se validan ademas con las suites headless (tools/verify.py).
CONTRACTS = [
    ("player_characterbody", "scripts/player/player_controller.gd",
     r"^extends CharacterBody3D\b"),
    ("player_scene_node", "scenes/main.tscn",
     r'\[node name="Player" type="CharacterBody3D" parent="\."'),
    ("player_collision_shape", "scenes/main.tscn",
     r'\[node name="Collision" type="CollisionShape3D" parent="Player"\]'),
    ("weapon_manager_node", "scenes/main.tscn",
     r'\[node name="WeaponManager"'),
    ("health_component_node", "scenes/main.tscn",
     r'\[node name="Health"'),
    ("health_component_class", "systems/combat/health_component.gd",
     r"^class_name HealthComponent\b"),
    ("weapon_manager_class", "systems/combat/weapon_manager.gd",
     r"^class_name WeaponManager\b"),
    ("damage_system_class", "systems/combat/damage_system.gd",
     r"^class_name DamageSystem\b"),
    ("match_manager_class", "systems/match/match_manager.gd",
     r"^class_name MatchManager\b"),
    ("npc_controller_class", "systems/npc/npc_controller.gd",
     r"^class_name NpcController\b"),
    ("npc_characterbody", "systems/npc/npc_controller.gd",
     r"^extends CharacterBody3D\b"),
    ("vehicle_rigidbody", "systems/vehicle/military_vehicle.gd",
     r"^extends RigidBody3D\b"),
    ("pickup_area", "systems/combat/pickup_interaction.gd",
     r"^extends Area3D\b"),
    ("character_rig_class", "systems/characters/character_rig.gd",
     r"^class_name CharacterRig\b"),
    ("visual_assets_class", "systems/visuals/visual_assets.gd",
     r"^class_name VisualAssets\b"),
    ("bootstrap_npc", "scripts/core/game_bootstrap.gd",
     r"NpcSpawner\.new\(\)"),
    ("bootstrap_vehicle", "scripts/core/game_bootstrap.gd",
     r"MilitaryVehicle\.new\(\)"),
    ("bootstrap_match", "scripts/core/game_bootstrap.gd",
     r"MatchManager\.new\(\)"),
]

# Patrones de secretos partidos para que este archivo no se autodetecte.
SECRET_PATTERNS = [
    re.compile("AKIA" + r"[0-9A-Z]{16}"),
    re.compile("ghp_" + r"[A-Za-z0-9]{36}"),
    re.compile("github_pat_" + r"[A-Za-z0-9_]{40,}"),
    re.compile("sk-" + r"[A-Za-z0-9]{24,}"),
    re.compile(r"-----BEGIN " + r"(?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----"),
    re.compile(r"https://" + r"[^/\s:@]+:[^/\s@]+@github\.com"),
]


def configure_stdout() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(errors="replace")
        except Exception:
            pass


def git(args: list[str], check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", "-C", str(ROOT), *args],
        check=check,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
    )


# Los archivos de texto se normalizan (CRLF -> LF) antes de calcular su
# SHA-256 y su tamano en el manifiesto, para que el resultado sea identico en
# Windows y Linux independientemente de core.autocrlf.
CANONICAL_TEXT_SUFFIXES = {
    ".md", ".txt", ".gltf", ".json", ".jsonc", ".gd", ".py", ".tscn",
    ".tres", ".godot", ".cfg", ".yml", ".yaml", ".sh", ".ps1", ".csv",
    ".patch",
}
CANONICAL_TEXT_NAMES = {".gitignore", ".gdignore"}


def canonical_asset_bytes(path: Path) -> bytes:
    data = path.read_bytes()
    if path.suffix.lower() in CANONICAL_TEXT_SUFFIXES or path.name in CANONICAL_TEXT_NAMES:
        data = data.replace(b"\r\n", b"\n")
    return data


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_asset(path: Path) -> str:
    return sha256_bytes(canonical_asset_bytes(path))


def tracked_files() -> list[str]:
    out = git(["ls-files", "-z"]).stdout
    return [item for item in out.split("\0") if item]


def resolve_group(rel_path: str) -> dict[str, str] | None:
    matches = [g for g in MANIFEST_GROUPS if rel_path.startswith(g["prefix"])]
    if not matches:
        return None
    return max(matches, key=lambda g: len(g["prefix"]))


def build_manifest(tracked: list[str]) -> dict:
    asset_files = sorted(f for f in tracked if f.startswith("assets/"))
    files: dict[str, dict] = {}
    for rel in asset_files:
        if resolve_group(rel) is None:
            raise SystemExit(
                f"ERROR: '{rel}' no pertenece a ningun grupo de procedencia; "
                "anade su prefijo a MANIFEST_GROUPS en tools/audit.py"
            )
        path = ROOT / rel
        data = canonical_asset_bytes(path)
        files[rel] = {"sha256": sha256_bytes(data), "size": len(data)}
    return {
        "schema": 1,
        "generated_by": "tools/audit.py --update-manifest",
        "hash_algorithm": "sha256",
        "notes": (
            "Manifiesto de integridad de todos los archivos versionados bajo assets/. "
            "En archivos de texto se normaliza CRLF a LF antes de calcular tamano y "
            "SHA-256, de modo que los hashes son iguales en Windows y Linux. "
            "La licencia y procedencia de cada grupo esta en groups; el detalle por "
            "modelo de assets/visual esta en assets/visual/LICENSES.md."
        ),
        "groups": MANIFEST_GROUPS,
        "files": files,
    }


def write_manifest(manifest: dict) -> None:
    MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_PATH.write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def run_checks(tracked: list[str]) -> dict:
    checks: list[dict] = []

    def add(check_id: str, status: str, detail: str) -> None:
        checks.append({"id": check_id, "status": status, "detail": detail})

    # --- Git e higiene -------------------------------------------------
    try:
        git(["rev-parse", "--is-inside-work-tree"])
        add("git.repo", "PASS", "repositorio Git valido")
    except Exception as exc:  # pragma: no cover
        add("git.repo", "FAIL", f"no es un repo Git: {exc}")

    bad_paths = [
        f for f in tracked
        if f.startswith(FORBIDDEN_DIRS) or f.lower().endswith(FORBIDDEN_TRACKED_SUFFIXES)
    ]
    if bad_paths:
        add("git.no_build_artifacts", "FAIL",
            f"{len(bad_paths)} archivos de build/binarios versionados: {bad_paths[:5]}")
    else:
        add("git.no_build_artifacts", "PASS",
            "sin dist/, build/, .godot/ ni binarios de build versionados")

    env_files = [f for f in tracked if Path(f).name == ".env" or Path(f).name.startswith(".env.")]
    if env_files:
        add("git.no_env_files", "FAIL", f"archivos .env versionados: {env_files}")
    else:
        add("git.no_env_files", "PASS", "sin archivos .env versionados")

    dirty = git(["status", "--porcelain", "--untracked-files=no"]).stdout.strip()
    if dirty:
        add("git.clean_tracked", "WARN",
            "hay cambios locales sin commitear: " + ", ".join(
                line.strip() for line in dirty.splitlines()[:5]))
    else:
        add("git.clean_tracked", "PASS", "arbol de archivos versionados limpio")

    # --- Activos y manifiesto -----------------------------------------
    asset_files = sorted(f for f in tracked if f.startswith("assets/"))
    untracked_assets = git(
        ["ls-files", "--others", "--exclude-standard", "--", "assets"]
    ).stdout.splitlines()
    if untracked_assets:
        add("assets.untracked", "FAIL",
            f"{len(untracked_assets)} activos sin versionar (git add): {untracked_assets[:5]}")
    else:
        add("assets.untracked", "PASS", "sin activos sin versionar bajo assets/")

    oversize = []
    for rel in asset_files:
        path = ROOT / rel
        if path.exists() and path.stat().st_size > MAX_TRACKED_BYTES:
            oversize.append(f"{rel} ({path.stat().st_size} B)")
    if oversize:
        add("assets.size_limit", "FAIL",
            f"archivos mayores de {MAX_TRACKED_BYTES // (1024 * 1024)} MiB: {oversize[:5]}")
    else:
        add("assets.size_limit", "PASS",
            f"{len(asset_files)} archivos versionados bajo assets/, ninguno supera "
            f"{MAX_TRACKED_BYTES // (1024 * 1024)} MiB")

    manifest_ok = False
    try:
        manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        manifest_files = manifest.get("files", {})
        groups = manifest.get("groups", [])
        group_errors = []
        for group in groups:
            if group.get("license") not in ALLOWED_LICENSES:
                group_errors.append(f"licencia no permitida en grupo {group.get('prefix')}: {group.get('license')}")
            for key in ("prefix", "pack", "author", "license", "source"):
                if not group.get(key):
                    group_errors.append(f"grupo sin campo {key}: {group}")
        tracked_assets_set = set(asset_files)
        manifest_set = set(manifest_files)
        missing = sorted(tracked_assets_set - manifest_set)
        extra = sorted(manifest_set - tracked_assets_set)
        mismatches = []
        for rel in sorted(manifest_set & tracked_assets_set):
            entry = manifest_files[rel]
            path = ROOT / rel
            if not path.exists():
                mismatches.append(f"{rel}: no existe en disco")
                continue
            data = canonical_asset_bytes(path)
            if entry.get("size") != len(data):
                mismatches.append(f"{rel}: tamano distinto")
                continue
            if entry.get("sha256") != sha256_bytes(data):
                mismatches.append(f"{rel}: sha256 distinto")
        if group_errors or missing or extra or mismatches:
            detail_parts = []
            if group_errors:
                detail_parts.append("grupos: " + "; ".join(group_errors[:3]))
            if missing:
                detail_parts.append(f"faltan en manifiesto: {missing[:5]}")
            if extra:
                detail_parts.append(f"sobran en manifiesto: {extra[:5]}")
            if mismatches:
                detail_parts.append(f"hashes/tamanos distintos: {mismatches[:5]}")
            add("assets.manifest_integrity", "FAIL", " | ".join(detail_parts))
        else:
            manifest_ok = True
            add("assets.manifest_integrity", "PASS",
                f"{len(manifest_files)} archivos de assets/ verificados por SHA-256 y tamano")
    except Exception as exc:
        add("assets.manifest_integrity", "FAIL", f"no se pudo validar el manifiesto: {exc}")

    # Nombres de activos ajenos a la politica de contenido original.
    suspicious_assets = [
        f for f in asset_files
        if any(tok in f.lower() for tok in FORBIDDEN_ASSET_TOKENS)
    ]
    if suspicious_assets:
        add("assets.original_names", "FAIL",
            f"nombres de activos sospechosos: {suspicious_assets[:5]}")
    else:
        add("assets.original_names", "PASS",
            "ningun activo versionado contiene marcas o nombres de terceros prohibidos")

    # --- Licencias ------------------------------------------------------
    missing_license_files = [f for f in REQUIRED_LICENSE_FILES if not (ROOT / f).is_file()]
    if missing_license_files:
        add("licenses.files", "FAIL", f"faltan archivos de licencia: {missing_license_files}")
    else:
        add("licenses.files", "PASS",
            f"{len(REQUIRED_LICENSE_FILES)} archivos de licencia/atribucion presentes")

    visual_glbs = sorted(
        f for f in asset_files if f.startswith("assets/visual/") and f.lower().endswith(".glb")
    )
    licenses_doc = ROOT / "assets" / "visual" / "LICENSES.md"
    if not licenses_doc.is_file():
        add("licenses.visual_glb_inventory", "FAIL", "falta assets/visual/LICENSES.md")
    else:
        doc_text = licenses_doc.read_text(encoding="utf-8", errors="replace")
        undocumented = [
            f for f in visual_glbs
            if Path(f).name not in doc_text and f not in doc_text
        ]
        if undocumented:
            add("licenses.visual_glb_inventory", "FAIL",
                f"GLB sin entrada en LICENSES.md: {undocumented}")
        elif not visual_glbs:
            add("licenses.visual_glb_inventory", "FAIL", "no hay GLB en assets/visual/")
        else:
            add("licenses.visual_glb_inventory", "PASS",
                f"{len(visual_glbs)} GLB de assets/visual/ documentados en LICENSES.md")

    # --- Proyecto, escenas y contratos ---------------------------------
    project_file = ROOT / "project.godot"
    if not project_file.is_file():
        add("project.config", "FAIL", "falta project.godot")
    else:
        project_text = project_file.read_text(encoding="utf-8", errors="replace")
        problems = []
        if 'run/main_scene="res://scenes/main.tscn"' not in project_text:
            problems.append("run/main_scene no apunta a res://scenes/main.tscn")
        if "Forward Plus" not in project_text:
            problems.append("project.godot no declara Forward Plus")
        if problems:
            add("project.config", "FAIL", "; ".join(problems))
        else:
            add("project.config", "PASS",
                "main_scene=res://scenes/main.tscn, render Forward Plus")

    res_refs: list[tuple[str, str]] = []
    missing_refs: list[tuple[str, str]] = []
    for rel in tracked:
        if not rel.endswith((".gd", ".tscn", ".tres", ".godot")):
            continue
        path = ROOT / rel
        if not path.is_file():
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for match in re.findall(r'res://([^\s"\'\)\]]+)', text):
            target = match.split('"')[0]
            res_refs.append((rel, target))
            if not (ROOT / target).exists():
                missing_refs.append((rel, target))
    if missing_refs:
        add("project.res_references", "FAIL",
            f"{len(missing_refs)} referencias res:// rotas: "
            + ", ".join(f"{a}->{b}" for a, b in missing_refs[:5]))
    else:
        add("project.res_references", "PASS",
            f"{len(res_refs)} referencias res:// resueltas en scripts y escenas")

    for contract_id, rel, pattern in CONTRACTS:
        path = ROOT / rel
        if not path.is_file():
            add(f"gameplay.{contract_id}", "FAIL", f"falta {rel}")
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        if re.search(pattern, text, re.MULTILINE):
            add(f"gameplay.{contract_id}", "PASS", f"{rel} cumple el contrato")
        else:
            add(f"gameplay.{contract_id}", "FAIL",
                f"{rel} no contiene el patron esperado: {pattern}")

    missing_tests = [
        t for t in EXPECTED_TEST_SUITES
        if not (ROOT / t).is_file() or "quit(" not in (ROOT / t).read_text(encoding="utf-8", errors="replace")
    ]
    if missing_tests:
        add("tests.inventory", "FAIL", f"suites ausentes o sin quit(): {missing_tests}")
    else:
        add("tests.inventory", "PASS",
            f"{len(EXPECTED_TEST_SUITES)} suites headless esperadas presentes")

    # --- Python y secretos ---------------------------------------------
    py_errors = []
    py_files = [f for f in tracked if f.endswith(".py")]
    for rel in py_files:
        path = ROOT / rel
        try:
            compile(path.read_text(encoding="utf-8-sig", errors="replace"), rel, "exec")
        except SyntaxError as exc:
            py_errors.append(f"{rel}:{exc.lineno}: {exc.msg}")
    if py_errors:
        add("python.syntax", "FAIL", "; ".join(py_errors[:5]))
    else:
        add("python.syntax", "PASS", f"{len(py_files)} scripts Python compilan sin errores")

    findings: list[str] = []
    scanned = 0
    for rel in tracked:
        path = ROOT / rel
        if not path.is_file():
            continue
        suffix = path.suffix.lower()
        if suffix not in TEXT_SUFFIXES and path.name not in (".gitignore", ".gdignore"):
            continue
        try:
            data = path.read_bytes()
        except OSError:
            continue
        if len(data) > 2 * 1024 * 1024 or b"\x00" in data[:4096]:
            continue
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError:
            continue
        scanned += 1
        for number, line in enumerate(text.splitlines(), start=1):
            for pattern in SECRET_PATTERNS:
                if pattern.search(line):
                    findings.append(f"{rel}:{number}")
                    break
    if findings:
        add("secrets.scan", "FAIL", f"posibles secretos: {findings[:8]}")
    else:
        add("secrets.scan", "PASS",
            f"{scanned} archivos de texto versionados sin patrones de secretos")

    # --- Documentacion de auditoria ------------------------------------
    missing_audit = [f for f in REQUIRED_AUDIT_FILES if not (ROOT / f).is_file()]
    if missing_audit:
        add("audit.files", "FAIL", f"faltan archivos de auditoria: {missing_audit}")
    else:
        add("audit.files", "PASS",
            f"{len(REQUIRED_AUDIT_FILES)} archivos de auditoria/CI presentes")

    return {
        "schema": 1,
        "tool": "tools/audit.py",
        "timestamp_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "manifest_ok": manifest_ok,
        "checks": checks,
    }


def summary(report: dict) -> dict:
    counts = {"PASS": 0, "FAIL": 0, "WARN": 0, "INFO": 0}
    for check in report["checks"]:
        counts[check["status"]] = counts.get(check["status"], 0) + 1
    return counts


def main(argv: list[str] | None = None) -> int:
    configure_stdout()
    parser = argparse.ArgumentParser(description="Auditoria de codigo y activos de GTA3-PILOT")
    parser.add_argument("--json", dest="json_path", help="ruta del informe JSON de salida")
    parser.add_argument(
        "--update-manifest",
        action="store_true",
        help="regenera docs/audit/asset_manifest.json con los hashes actuales",
    )
    args = parser.parse_args(argv)

    try:
        tracked = tracked_files()
    except Exception as exc:
        print(f"ERROR: no se pudo listar el arbol versionado con git: {exc}")
        return 2

    if args.update_manifest:
        try:
            manifest = build_manifest(tracked)
            write_manifest(manifest)
        except SystemExit as exc:
            print(exc)
            return 2
        print(f"Manifiesto actualizado: {MANIFEST_PATH.relative_to(ROOT)} "
              f"({len(manifest['files'])} archivos)")

    report = run_checks(tracked)

    try:
        head = git(["rev-parse", "HEAD"]).stdout.strip()
        branch = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()
    except Exception:
        head, branch = "", ""
    report["repo"] = {"head": head, "branch": branch}

    counts = summary(report)
    report["summary"] = counts
    report["ok"] = counts["FAIL"] == 0

    print("AUDITORIA GTA3-PILOT")
    print(f"Commit: {head or '?'} ({branch or '?'})")
    for check in report["checks"]:
        print(f"[{check['status']}] {check['id']}: {check['detail']}")
    print(
        "RESULTADO: "
        f"{counts['PASS']} OK, {counts['FAIL']} FALLOS, {counts['WARN']} AVISOS"
    )

    if args.json_path:
        out_path = Path(args.json_path)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(
            json.dumps(report, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8",
            newline="\n",
        )
        print(f"Informe JSON: {out_path}")

    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
