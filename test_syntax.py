#!/usr/bin/env python3
"""Script de verificación de sintaxis del launcher."""

import py_compile
import sys

# Ruta al launcher
launcher_path = "launcher.py"

print(f"Verificando sintaxis de: {launcher_path}")
print("-" * 60)

try:
    py_compile.compile(launcher_path, doraise=True)
    print("[OK] Sintaxis CORRECTA")
    print("El archivo launcher.py no tiene errores de sintaxis y se puede ejecutar.")
    exit(0)
except py_compile.PyCompileError as e:
    print("[ERROR] Error de sintaxis encontrado:")
    print(str(e))
    exit(1)