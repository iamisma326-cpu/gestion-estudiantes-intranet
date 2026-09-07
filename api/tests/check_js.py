#!/usr/bin/env python3
"""Verifica sintaxis de todos los .js del proyecto con node --check."""
import subprocess, pathlib, sys

raiz = pathlib.Path(__file__).resolve().parent.parent
errores = 0
for f in sorted(raiz.glob("js/**/*.js")):
    r = subprocess.run(["node", "--check", str(f)], capture_output=True, text=True)
    if r.returncode != 0:
        errores += 1
        print(f"ERROR {f.relative_to(raiz)}")
        print(r.stderr[:400])
print("SINTAXIS JS OK — 0 errores" if errores == 0 else f"FALLOS: {errores}")
sys.exit(1 if errores else 0)
