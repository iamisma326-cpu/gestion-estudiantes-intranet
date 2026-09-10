#!/usr/bin/env python3
"""gen_diagrama.py — genera el diagrama relacional ER de gestion_estudiantes.

Lee la estructura VIVA desde information_schema (tablas, columnas, FKs) y
produce un HTML con layout por capas topológicas (catálogos → transaccionales)
que se renderiza a PNG con Chrome headless.

Uso:
    python3 api/docs/gen_diagrama.py            # genera api/docs/diagrama_bd.html
    # luego abrir el HTML en Chrome y capturar, o usar el método CDP habitual

Requisitos: MariaDB local con acceso root por socket; Pillow opcional (recorte).
"""
import html
import pathlib
import subprocess
import sys

DB = "gestion_estudiantes"
SALIDA = pathlib.Path(__file__).parent / "diagrama_bd.html"

def sql(q: str) -> str:
    r = subprocess.run(["mariadb", "-u", "root", DB, "-B", "-e", q],
                       capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"ERROR SQL: {r.stderr}")
    return r.stdout

# ---------- 1. columnas por tabla ----------
cols = {}
for linea in sql("SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE, COLUMN_KEY, EXTRA FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='{DB}' AND TABLE_NAME NOT LIKE 'vw_%' ORDER BY TABLE_NAME, ORDINAL_POSITION;".replace("{DB}", DB)).strip().split("\n")[1:]:
    t, c, ty, key, extra = linea.split("\t")
    cols.setdefault(t, []).append((c, ty, key, extra))

# ---------- 2. FKs ----------
fks = []
for fila in sql("SELECT TABLE_NAME, COLUMN_NAME, REFERENCED_TABLE_NAME, REFERENCED_COLUMN_NAME FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA='{DB}' AND REFERENCED_TABLE_NAME IS NOT NULL;".replace("{DB}", DB)).strip().split("\n")[1:]:
    fks.append(fila.split("\t"))

# ---------- 3. capas topológicas ----------
nivel = {t: 0 for t in cols}
for _ in range(len(cols)):  # iterar hasta estabilizar
    for h, _, padre, _ in fks:
        if h in nivel and padre in nivel:
            nivel[h] = max(nivel[h], nivel[padre] + 1)

capas = {}
for t, n in nivel.items():
    capas.setdefault(n, []).append(t)

# ---------- 4. layout ----------
COL_ANCHO = 300
CAJA_ALTO_LINEA = 22
CAJA_BASE = 46
SEP_X, SEP_Y = 40, 70
pos = {}
x = 40
for n in sorted(capas):
    max_cols = max(len(cols[t]) for t in capas[n])
    y = 80 + n * (max(len(cols[t2]) for c2 in capas.values() for t2 in c2) * CAJA_ALTO_LINEA + CAJA_BASE + SEP_Y) if False else 80
# layout simple: columnas = capas, filas apiladas dentro de cada capa
for n in sorted(capas):
    pass
# (fallback legible: rejilla por capas)
x = 40
y_por_capa = {}
max_altura_capa = {}
for n in sorted(capas):
    altura = sum(CAJA_BASE + len(cols[t]) * CAJA_ALTO_LINEA + 16 for t in capas[n]) + SEP_Y * (len(capas[n]) - 1)
    max_altura_capa[n] = altura
x = 40
y_por_capa = {}
max_altura_capa = {}
# rejilla balanceada: cada capa en su fila, tablas repartidas de izquierda a derecha
for n in sorted(capas):
    y = 80
    for t in sorted(capas[n]):
        pos[t] = (x, y, COL_ANCHO, CAJA_BASE + len(cols[t]) * CAJA_ALTO_LINEA)
        x += COL_ANCHO + SEP_X
    y_por_capa[n] = y
    x = 40

# ahora apilar capas verticalmente con las alturas reales
y_cursor = 80
for n in sorted(capas):
    altura_capa = max(CAJA_BASE + len(cols[t]) * CAJA_ALTO_LINEA for t in capas[n])
    for t in capas[n]:
        px, _, w, h = pos[t]
        pos[t] = (px, y_cursor, w, h)
    y_cursor += altura_capa + 90  # separación entre capas

ancho_lienzo = max(px + w for px, _, _, w in pos.values()) + 40
alto_lienzo = y_cursor + 60

# ---------- 5. HTML ----------
def caja(t):
    px, py, w, h = pos[t]
    filas = "".join(
        f'<div class="row"><span class="cn">{html.escape(c)}</span><span class="ct">{html.escape(ty)}</span></div>'
        for c, ty, key, extra in cols[t]
    )
    pk_marca = lambda key, c: ("&#128273; " if key == "PRI" else ("&#8599; " if key == "MUL" else ""))
    return f'<div class="tabla" style="left:{px}px;top:{py}px;width:{w}px;height:{h}px"><div class="tt">{html.escape(t)}</div>{filas}</div>'

def linea(hijo, col, padre, pcol):
    hx, hy, hw, hh = pos[hijo]
    px, py, pw, ph = pos[padre]
    x1, y1 = hx + hw, hy + hh / 2      # borde derecho del hijo
    x2, y2 = px, py + ph / 2            # borde izquierdo del padre
    mx = (x1 + x2) / 2
    return (f'<path d="M {x1} {y1} C {mx} {y1}, {mx} {y2}, {x2} {y2}" '
            f'class="fk" data-h="{hijo}" data-p="{padre}"/>')

cajas = "".join(caja(t) for t in sorted(pos))
lineas = "".join(linea(h, c, p, pc) for h, c, p, pc in fks)

HTML = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Diagrama BD gestion_estudiantes (3NF)</title>
<style>
  body {{ margin:0; background:#0f172a; font-family: system-ui, sans-serif; }}
  .lienzo {{ position:relative; width:{ancho_lienzo}px; height:{alto_lienzo}px; background:#0f172a; }}
  .titulo {{ position:absolute; top:10px; left:40px; color:#94a3b8; font-size:20px; }}
  .subtitulo {{ position:absolute; top:36px; left:40px; color:#64748b; font-size:12px; }}
  .tabla {{ position:absolute; background:#1e293b; border:1px solid #334155; border-radius:8px; overflow:hidden; }}
  .tt {{ background:#0369a1; color:#e0f2fe; padding:6px 10px; font-weight:600; font-size:13px; }}
  .row {{ display:flex; justify-content:space-between; padding:1px 10px; font-size:11px; color:#cbd5e1; }}
  .cn {{ }} .ct {{ color:#64748b; margin-left:8px; }}
  svg {{ position:absolute; top:0; left:0; pointer-events:none; }}
  .fk {{ stroke:#38bdf8; stroke-width:1.2; fill:none; opacity:.55; }}
  .leyenda {{ position:absolute; bottom:10px; left:40px; color:#64748b; font-size:11px; }}
</style></head>
<body><div class="lienzo">
  <div class="titulo">Instituto Argentina — BD gestion_estudiantes (3NF v2)</div>
  <div class="subtitulo">{len(cols)} tablas · {len(fks)} claves foráneas · {sum(len(v) for v in cols.values())} columnas · generado {__import__("datetime").date.today()}</div>
  <svg width="{ancho_lienzo}" height="{alto_lienzo}">{lineas}</svg>
  {cajas}
  <div class="leyenda">&#128273; = PK &nbsp; &#8599; = FK &nbsp; líneas azules = relaciones (FK → tabla referenciada)</div>
</div></body></html>"""

SALIDA.write_text(HTML)
print(f"HTML OK: {len(cols)} tablas, {len(fks)} FKs, lienzo {ancho_lienzo}x{alto_lienzo}px, capas={len(capas)}")
print(f"→ {SALIDA}")
