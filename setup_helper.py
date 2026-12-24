#!/usr/bin/env python3
"""
GTA3-PILOT Setup Helper

Ayuda a instalar Godot y exportar el proyecto GTA3-PILOT.
"""

import os
import sys
import subprocess
from pathlib import Path

def check_godot_installed():
    """Verifica si Godot está instalado."""
    # Verificar en PATH
    godot = shutil.which("godot")
    if godot:
        return godot
    
    # Verificar ubicaciones comunes
    common_paths = [
        Path(r"C:\Program Files\Godot"),
        Path(r"C:\Program Files (x86)\Godot"),
        Path(r"C:\Godot"),
        Path.home() / "Godot",
        Path.home() / "Downloads",
        Path.home() / "Desktop",
    ]
    
    for base_path in common_paths:
        if not base_path.exists():
            continue
        for godot_file in base_path.rglob("Godot*.exe"):
            if godot_file.is_file():
                return str(godot_file)
    
    return None

def install_godot():
    """Guía al usuario para instalar Godot."""
    print("=" * 60)
    print("GTA3-PILOT Setup Helper")
    print("=" * 60)
    print()
    print("No se encontró Godot 4.3+ en tu sistema.")
    print()
    print("Para jugar GTA3-PILOT, necesitas instalar Godot 4.3+.")
    print()
    print("PASOS PARA INSTALAR GODOT:")
    print("1. Ve a: https://godotengine.org/download/windows")
    print("2. Descarga la versión 4.3+ para Windows")
    print("3. Extrae el archivo ZIP")
    print("4. Copia el ejecutable Godot_v4*.exe a una ubicación permanente")
    print("5. Opcional: Agrega la carpeta al PATH del sistema")
    print()
    print("Una vez instalado, ejecuta este script nuevamente para exportar el proyecto.")
    print()
    
    # Intentar descargar Godot automáticamente
    choice = input("¿Deseas que intente descargar Godot automáticamente? (s/n): ")
    if choice.lower() in ('s', 'y', 'si', 'yes'):
        try:
            import urllib.request
            print("\nDescargando Godot 4.3 para Windows...")
            print("(Esto puede tardar unos minutos)")
            
            # URL de Godot 4.3 para Windows
            godot_url = "https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_win64.exe.zip"
            download_path = Path.home() / "Downloads" / "Godot_v4.3-stable_win64.exe.zip"
            
            urllib.request.urlretrieve(godot_url, str(download_path))
            print(f"Descargado: {download_path}")
            print("\nExtrae el ZIP y ejecuta el Godot.exe")
            
        except Exception as e:
            print(f"Error descargando: {e}")
            print("Descarga manualmente desde: https://godotengine.org/download/windows")

def export_project(godot_path):
    """Exporta el proyecto usando Godot."""
    project_root = Path(__file__).parent.resolve()
    
    print("=" * 60)
    print("Exportando proyecto GTA3-PILOT")
    print("=" * 60)
    print()
    
    # Verificar que existe el proyecto
    if not (project_root / "project.godot").exists():
        print("❌ No se encontró project.godot")
        return False
    
    # Crear directorio dist si no existe
    dist_dir = project_root / "dist"
    dist_dir.mkdir(exist_ok=True)
    
    # Comando de exportación
    # Godot --headless --export "Preset" "output"
    cmd = [
        godot_path,
        "--headless",
        "--export",
        "Default",  # Nombre del preset en export_presets.cfg
        str(dist_dir / "GTA3-PILOT.exe")
    ]
    
    print(f"Ejecutando: {' '.join(cmd)}")
    print()
    
    try:
        result = subprocess.run(
            cmd,
            cwd=str(project_root),
            capture_output=True,
            text=True,
            timeout=60
        )
        
        print("Salida:")
        print(result.stdout)
        
        if result.stderr:
            print("Errores:")
            print(result.stderr)
        
        if result.returncode == 0:
            print("✅ Exportación completada exitosamente!")
            print(f"   Ejecutable: {dist_dir / 'GTA3-PILOT.exe'}")
            return True
        else:
            print(f"❌ Error en la exportación (código: {result.returncode})")
            return False
            
    except subprocess.TimeoutExpired:
        print("❌ La exportación tardó demasiado (timeout 60s)")
        return False
    except Exception as e:
        print(f"❌ Error ejecutando Godot: {e}")
        return False

def main():
    """Función principal."""
    print()
    print("=" * 60)
    print("GTA3-PILOT Setup Helper")
    print("=" * 60)
    print()
    
    # Verificar si Godot está instalado
    godot_path = check_godot_installed()
    
    if godot_path:
        print(f"✅ Godot encontrado: {godot_path}")
        print()
        
        # Verificar versión
        try:
            result = subprocess.run(
                [godot_path, "--version"],
                capture_output=True,
                text=True,
                timeout=10
            )
            version = (result.stdout + result.stderr).strip()
            print(f"Versión: {version}")
            
            if "4." in version:
                print("✅ Versión compatible (Godot 4.x)")
                print()
                
                # Exportar proyecto
                choice = input("¿Exportar el proyecto ahora? (s/n): ")
                if choice.lower() in ('s', 'y', 'si', 'yes'):
                    export_project(godot_path)
                else:
                    print("\nPara exportar manualmente:")
                    print("1. Abre Godot")
                    print("2. Importa el proyecto (project.godot)")
                    print("3. Project → Export → Add → Windows Desktop")
                    print("4. Export Project → dist/GTA3-PILOT.exe")
            else:
                print("❌ Versión incompatible (se requiere Godot 4.x)")
                
        except Exception as e:
            print(f"Error verificando versión: {e}")
    else:
        install_godot()

if __name__ == "__main__":
    import shutil
    main()