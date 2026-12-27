#!/usr/bin/env python3
"""
GTA3-PILOT — Launch Script

Punto de entrada para iniciar el prototipo GTA3-PILOT.
Maneja la verificación de actualizaciones sin bloquear el inicio del juego.

Features:
- Verificación de actualizaciones con timeout y manejo de errores
- No cierra el programa ante HTTP 404 o errores de red
- Intenta iniciar el juego Godot 4.3
- Mensajes claros al usuario
- Logs de diagnóstico guardados fuera de la carpeta de actualizaciones
"""

import os
import sys
import json
import time
import shutil
import hashlib
import logging
from pathlib import Path
from datetime import datetime

# Configurar codificación de consola para soportar Unicode en Windows
if sys.platform == "win32":
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    sys.stderr.reconfigure(encoding='utf-8', errors='replace')

# Configuración de logging - fuera de carpetas que se sustituyen en actualizaciones
LOG_DIR = Path.home() / ".gta3pilot_logs"
LOG_DIR.mkdir(parents=True, exist_ok=True)
LOG_FILE = LOG_DIR / "launcher.log"

logging.basicConfig(
    level=logging.INFO,
    format="[%(asctime)s] %(levelname)s: %(message)s",
    handlers=[
        logging.FileHandler(LOG_FILE, encoding="utf-8"),
        logging.StreamHandler(sys.stdout),
    ],
)
logger = logging.getLogger("GTA3-PILOT-Launcher")

# Rutas del proyecto
PROJECT_ROOT = Path(__file__).parent.resolve()
GAME_DIR = PROJECT_ROOT
USER_DATA_DIR = Path.home() / ".gta3pilot"
INSTALLED_VERSION_FILE = USER_DATA_DIR / "installed_version.json"
DIST_DIR = GAME_DIR / "dist"
BACKUP_DIR = GAME_DIR / ".backup"

# Configuración del juego
GAME_NAME = "GTA3-PILOT"
CONFIGURED_VERSION = "0.1.0"  # Desde project.godot config_version
GODOT_SCENE = "res://scenes/main.tscn"


def get_installed_version() -> str:
    """Lee la versión instalada desde el archivo de usuario."""
    if INSTALLED_VERSION_FILE.exists():
        try:
            with INSTALLED_VERSION_FILE.open("r", encoding="utf-8") as f:
                data = json.load(f)
                return data.get("version", "0.0.0")
        except (json.JSONDecodeError, IOError):
            pass
    return "0.0.0"


def save_installed_version(version: str, sha256: str = "") -> None:
    """Guarda la versión instalada."""
    USER_DATA_DIR.mkdir(parents=True, exist_ok=True)
    INSTALLED_VERSION_FILE.write_text(
        json.dumps({"version": version, "sha256": sha256}, indent=2),
        encoding="utf-8",
    )


def sha256_file(path: Path) -> str:
    """Calcula el SHA-256 de un archivo."""
    sha256 = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(8192), b""):
            sha256.update(chunk)
    return sha256.hexdigest()


def check_for_update(timeout: int = 10) -> dict | None:
    """
    Verifica si hay una nueva versión en GitHub Releases.
    Retorna información de la release o None si hay error/sin actualizaciones.
    """
    github_repo = "horebazo961/GTA3-PILOT"
    api_url = f"https://api.github.com/repos/{github_repo}/releases/latest"

    try:
        import urllib.request
        req = urllib.request.Request(
            api_url,
            headers={
                "User-Agent": "GTA3-PILOT-Launcher/1.0",
                "Accept": "application/vnd.github.v3+json",
            },
        )
        start_time = time.time()
        with urllib.request.urlopen(req, timeout=timeout) as response:
            elapsed = time.time() - start_time
            data = json.loads(response.read().decode("utf-8"))
            
            tag_name = data.get("tag_name", "").lstrip("v")
            release_name = data.get("name", "")
            release_body = data.get("body", "")
            
            return {
                "tag_name": tag_name,
                "name": release_name,
                "body": release_body,
                "html_url": data.get("html_url", ""),
                "published_at": data.get("published_at", ""),
                "assets": data.get("assets", []),
                "http_status": response.status,
                "response_time": elapsed,
            }
    except urllib.error.HTTPError as e:
        status = e.code
        logger.warning(f"HTTP Error al verificar actualizaciones: {status}")
        if status == 404:
            # No hay releases publicadas - esto NO debe bloquear el juego
            return {
                "error": "not_found",
                "message": "No hay versiones publicadas para actualizar.",
                "http_status": status,
                "block_game": False,  # IMPORTANTE: no bloquear el juego
            }
        elif status == 403:
            # Rate limiting o forbidden
            return {
                "error": "forbidden",
                "message": "Se alcanzó el límite de solicitudes o acceso prohibido.",
                "http_status": status,
                "block_game": False,
            }
        else:
            return {
                "error": "http_error",
                "message": f"Error HTTP {status} al verificar actualizaciones.",
                "http_status": status,
                "block_game": False,
            }
    except urllib.error.URLError as e:
        logger.error(f"Error de red al verificar actualizaciones: {e}")
        return {
            "error": "network_error",
            "message": f"Sin conexión a Internet o error de red: {e.reason}",
            "http_status": None,
            "block_game": False,  # No bloquear el juego si no hay red
        }
    except json.JSONDecodeError as e:
        logger.error(f"Error analizando respuesta JSON: {e}")
        return {
            "error": "invalid_response",
            "message": "Respuesta inválida del servidor de actualizaciones.",
            "http_status": None,
            "block_game": False,
        }
    except Exception as e:
        logger.error(f"Error inesperado verificando actualizaciones: {e}")
        return {
            "error": "unknown_error",
            "message": f"Error inesperado: {e}",
            "http_status": None,
            "block_game": False,
        }


def find_game_executable() -> Path | None:
    """Busca el ejecutable del juego en las ubicaciones de distribución."""
    # Buscar en dist/ (Windows)
    search_dirs = [
        DIST_DIR,
        GAME_DIR / "win64",
        GAME_DIR / "win32",
        GAME_DIR / "x64",
        GAME_DIR / "x86",
        GAME_DIR,
    ]
    
    for search_dir in search_dirs:
        if not search_dir.exists():
            continue
        # Primero buscar el ejecutable principal (no console)
        for exe_file in search_dir.glob("*.exe"):
            if exe_file.is_file() and exe_file.stat().st_size > 0:
                # Preferir GTA3-PILOT.exe sobre GTA3-PILOT.console.exe
                if "console" not in exe_file.name.lower():
                    logger.info(f"Ejecutable encontrado: {exe_file}")
                    return exe_file
        # Si no se encontró el principal, buscar cualquier .exe
        for exe_file in search_dir.glob("*.exe"):
            if exe_file.is_file() and exe_file.stat().st_size > 0:
                logger.info(f"Ejecutable encontrado: {exe_file}")
                return exe_file
        # Buscar recursivamente en subdirectorios
        for exe_file in search_dir.rglob("*.exe"):
            if exe_file.is_file() and exe_file.stat().st_size > 0:
                if "console" not in exe_file.name.lower():
                    logger.info(f"Ejecutable encontrado: {exe_file}")
                    return exe_file
    
    logger.warning("No se encontró ejecutable de juego exportado")
    return None


def find_godot_executable() -> Path | None:
    """Busca el ejecutable de Godot en el sistema."""
    # 1. Buscar en PATH
    godot_exe = shutil.which("godot")
    if godot_exe:
        logger.info(f"Godot encontrado en PATH: {godot_exe}")
        return Path(godot_exe)
    
    # 2. Buscar en ubicaciones comunes de Windows
    common_paths = [
        Path(r"C:\Program Files\Godot"),
        Path(r"C:\Program Files (x86)\Godot"),
        Path(r"C:\Godot"),
        Path.home() / "Godot",
        Path.home() / "Downloads",
        Path.home() / "Desktop",
    ]
    
    # Patrones de nombres habituales de Godot 4
    godot_patterns = [
        "Godot_v4*.exe",
        "Godot*.exe", 
        "godot*.exe",
        "Godot.exe",
        "godot.exe",
    ]
    
    for base_path in common_paths:
        if not base_path.exists():
            continue
        for pattern in godot_patterns:
            for godot_file in base_path.rglob(pattern):
                if godot_file.is_file() and godot_file.stat().st_size > 0:
                    logger.info(f"Godot encontrado: {godot_file}")
                    return godot_file
    
    logger.warning("Godot no encontrado en el sistema")
    return None


def verify_godot_version(godot_exe: Path) -> bool:
    """Verifica que la versión de Godot sea compatible con el proyecto."""
    try:
        import subprocess
        result = subprocess.run(
            [str(godot_exe), "--version"],
            capture_output=True,
            text=True,
            timeout=10,
            creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0) if sys.platform == 'win32' else 0
        )
        version_output = (result.stdout + result.stderr).strip()
        logger.info(f"Versión de Godot: {version_output}")
        
        # Verificar que sea Godot 4.x
        if "4." in version_output:
            return True
        else:
            logger.warning(f"Versión de Godot no compatible: {version_output}")
            return False
    except Exception as e:
        logger.error(f"Error verificando versión de Godot: {e}")
        return False


def launch_game() -> int:
    """
    Intenta lanzar el juego real.
    
    Modalidad A: Ejecutable exportado (dist/*.exe)
    Modalidad B: Godot instalado (godot --path PROJECT_ROOT)
    """
    import subprocess
    
    print(f"\n{'='*60}")
    print(f"GTA3-PILOT — Versión {get_installed_version()}")
    print(f"{'='*60}")
    
    # === MODALIDAD A: Ejecutable exportado ===
    exe_path = find_game_executable()
    if exe_path:
        logger.info(f"Modalidad A: Ejecutando desde {exe_path}")
        print(f"Ejecutando juego: {exe_path}")
        print(" ")
        print("Controles:")
        print("  WASD: Mover")
        print("  Mouse: Mirar (clic izq. disparar, clic der. apuntar)")
        print("  Espacio: Saltar")
        print("  Shift: Sprintar")
        print("  E: Interactuar / inventario / entrar o salir del vehículo")
        print("  F: Recoger objeto")
        print("  R: Recargar arma")
        print("  1/2/3: Seleccionar arma")
        print("  V: Cambiar cámara (TPS/FPS)")
        print("  Esc: Cursor libre")
        print(" ")
        print("¡Disfruta de GTA3-PILOT!")
        print()
        
        try:
            # Directorio de trabajo del juego (donde está el .exe)
            game_workdir = exe_path.parent
            
            # Opciones de creación de proceso para Windows
            popen_kwargs = {
                "cwd": str(game_workdir),
            }
            
            if sys.platform == "win32":
                # Windows: no bloquear la consola del launcher
                popen_kwargs["creationflags"] = (
                    subprocess.DETACHED_PROCESS | 
                    subprocess.CREATE_NEW_PROCESS_GROUP
                )
            
            # Iniciar el proceso del juego SIN esperar
            process = subprocess.Popen(
                [str(exe_path)],
                **popen_kwargs
            )
            
            logger.info(f"Juego iniciado exitosamente. PID: {process.pid}")
            print(f"Juego iniciado (PID: {process.pid})")
            print("Puede cerrar esta ventana o mantenerla abierta.")
            
            # No esperamos a que termine el juego - el launcher puede cerrarse
            return 0
            
        except Exception as e:
            logger.error(f"Error al ejecutar el juego: {e}", exc_info=True)
            print(f"Error al ejecutar el juego: {e}")
            return 1
    
    # === MODALIDAD B: Godot instalado ===
    logger.info("Modalidad B: Buscando Godot instalado...")
    godot_exe = find_godot_executable()
    
    if godot_exe:
        logger.info(f"Godot encontrado: {godot_exe}")
        
        # Verificar versión de Godot
        if not verify_godot_version(godot_exe):
            print("La versión de Godot no es compatible (se requiere Godot 4.x)")
            print("Presione Enter para salir...")
            input()
            return 1
        
        print(f"Ejecutando proyecto con Godot: {godot_exe}")
        print(" ")
        print("Controles:")
        print("  WASD: Mover")
        print("  Mouse: Mirar (clic izq. disparar, clic der. apuntar)")
        print("  Espacio: Saltar")
        print("  Shift: Sprintar")
        print("  E: Interactuar / inventario / entrar o salir del vehículo")
        print("  F: Recoger objeto")
        print("  R: Recargar arma")
        print("  1/2/3: Seleccionar arma")
        print("  V: Cambiar cámara (TPS/FPS)")
        print("  Esc: Cursor libre")
        print(" ")
        print("¡Disfruta de GTA3-PILOT!")
        print()
        
        try:
            # Comando correcto: godot --path RUTA_DEL_PROYECTO
            cmd = [str(godot_exe), "--path", str(PROJECT_ROOT)]
            
            # Opciones de creación de proceso para Windows
            popen_kwargs = {
                "cwd": str(PROJECT_ROOT),
            }
            
            if sys.platform == "win32":
                popen_kwargs["creationflags"] = (
                    subprocess.DETACHED_PROCESS | 
                    subprocess.CREATE_NEW_PROCESS_GROUP
                )
            
            # Iniciar el proceso de Godot SIN esperar
            process = subprocess.Popen(cmd, **popen_kwargs)
            
            logger.info(f"Godot iniciado exitosamente. PID: {process.pid}")
            print(f"Godot iniciado (PID: {process.pid})")
            print("El juego se está cargando...")
            print("Puede cerrar esta ventana o mantenerla abierta.")
            
            return 0
            
        except Exception as e:
            logger.error(f"Error al ejecutar Godot: {e}", exc_info=True)
            print(f"Error al ejecutar Godot: {e}")
            return 1
    
    # === No se encontró Godot ni ejecutable ===
    logger.warning("No se encontró Godot ni ejecutable de juego")
    print("No se encontró el ejecutable del juego ni Godot instalado.")
    print(" ")
    print("Para jugar GTA3-PILOT necesitas:")
    print("  1. Godot 4.3+ instalado, O")
    print("  2. Un ejecutable exportado (dist/GTA3-PILOT.exe)")
    print(" ")
    print("Descarga Godot desde: https://godotengine.org/download")
    print(" ")
    print("Controles (para referencia):")
    print("  WASD: Mover")
    print("  Mouse: Mirar (clic izq. disparar, clic der. apuntar)")
    print("  Espacio: Saltar")
    print("  Shift: Sprintar")
    print("  E: Interactuar / inventario / entrar o salir del vehículo")
    print("  F: Recoger objeto")
    print("  R: Recargar arma")
    print("  1/2/3: Seleccionar arma")
    print("  V: Cambiar cámara (TPS/FPS)")
    print("  Esc: Cursor libre")
    print(" ")
    print("Presione Enter para salir...")
    input()
    return 1


def main() -> int:
    """Punto de entrada principal del launcher."""
    print("\n" + "=" * 60)
    print("GTA3-PILOT — Original 3D Urban Open-World Prototype")
    print("=" * 60)
    
    # Mostrar versión instalada
    installed_version = get_installed_version()
    print(f"Versión instalada: {installed_version}")
    print()
    
    # 1. Verificar actualizaciones (SIN bloquear el inicio)
    logger.info("Iniciando verificación de actualizaciones...")
    update_info = check_for_update(timeout=15)
    
    # Procesar información de actualizaciones
    if update_info:
        # Mostrar información pero NO bloquear
        if update_info.get("error") == "not_found":
            print("-> No hay versiones publicadas para actualizar.")
            print("   Se iniciara la version instalada.\n")
        elif update_info.get("error") == "network_error":
            print("-> No se pudo conectar con GitHub para verificar actualizaciones.")
            print("   Se iniciara la version instalada.\n")
        elif update_info.get("error") == "http_error":
            print(f"-> {update_info.get('message', 'Error desconocido')}")
            print("   Se iniciara la version instalada.\n")
        elif update_info.get("error") == "invalid_response":
            print("-> Respuesta invalida del servidor de actualizaciones.")
            print("   Se iniciara la version instalada.\n")
        else:
            # Hay una versión nueva disponible
            tag = update_info.get("tag_name", "unknown")
            print(f"-> Hay una actualizacion disponible: v{tag}")
            print("   Para actualizar, ejecute: python updater/updater.py")
            print("   Se iniciara la version instalada.\n")
    
    # 2. Comprobar que existe el ejecutable
    logger.info("Verificando ejecutable del juego...")
    
    # 3. Iniciar el juego
    print()
    print("Iniciando GTA3-PILOT...")
    print()
    
    result = launch_game()
    
    return result


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\n\nSaliendo de GTA3-PILOT launcher...")
        sys.exit(0)
    except Exception as e:
        logger.error(f"Error inesperado en launcher: {e}", exc_info=True)
        print(f"\nError inesperado: {e}")
        print("Se guardará un registro en el log para análisis.")
        print("Presione Enter para salir...")
        input()
        sys.exit(1)