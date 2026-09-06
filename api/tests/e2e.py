#!/usr/bin/env python3
"""E2E smoke test del backend gestion_estudiantes (PHP API)."""
import json
import subprocess
import sys

API = "http://127.0.0.1:8870/api"
PNG = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="
FALLAS = []

def req(metodo, ruta, token=None, cuerpo=None):
    cmd = ["curl", "-s", "-X", metodo, API + ruta, "-H", "Content-Type: application/json"]
    if token:
        cmd += ["-H", "Authorization: Bearer " + token]
    if cuerpo is not None:
        cmd += ["-d", json.dumps(cuerpo)]
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    try:
        return json.loads(out)
    except json.JSONDecodeError:
        return {"ok": False, "errores": ["JSON inválido: " + out[:200]]}

def check(nombre, cond, detalle=""):
    marca = "OK " if cond else "FAIL"
    print(f"[{marca}] {nombre}" + (f" — {detalle}" if detalle and not cond else ""))
    if not cond:
        FALLAS.append(nombre)

def tok(usuario, clave):
    r = req("POST", "/login", cuerpo={"usuario": usuario, "clave": clave})
    return r.get("token", "")

print("== logins ==")
ADMIN, SEC, TES, EST, DOC = (tok(*c) for c in
    [("admin","admin123"),("secretaria","sec123"),("tesoreria","tes123"),("74296138","74296138"),("docente","doc123")])
check("login 5 roles", all([ADMIN, SEC, TES, EST, DOC]))

print("== FLUJO CERO FILAS E0004 ==")
r = req("POST", "/matriculas/iniciar-tramite", SEC, {"estudiante":"E0004","carrera":"CEI","ciclo":"C1","turno":"M"})
MAT = r.get("registro", {}).get("codigo", "")
check("1. iniciar tramite", r.get("ok") and MAT.startswith("MAT-"), MAT)

r = req("POST", "/pagos/subir-voucher", SEC, {"estudiante":"E0004", "dataURL": PNG})
PAG = r.get("registro", {}).get("codigo", "")
check("2. subir voucher", r.get("ok") and PAG != "", PAG)

r = req("GET", "/matriculas/" + MAT, SEC)
check("   etapa avanzó a En validación", r["registro"]["etapa"] == "En validación", r["registro"].get("etapa"))

r = req("POST", f"/pagos/{PAG}/validar-voucher", TES, {"aprobar": True})
check("3. tesorería valida voucher", r.get("ok"))

r = req("POST", "/estudiantes/E0004/aprobar-foto", SEC)
check("4. secretaría aprueba foto", r.get("ok"))

r = req("POST", f"/matriculas/{MAT}/conformidad", SEC)
check("5. conformidad final", r.get("ok"), str(r.get("errores")))

r = req("GET", "/matriculas/restantes?semestre=2026-I&carrera=CEI&turno=M", SEC)
check("   vacante consumida (2/30)", r["registro"]["ocupadas"] == 2, str(r["registro"]))

r = req("POST", "/matriculas/iniciar-tramite", SEC, {"estudiante":"E0004","carrera":"CEI","ciclo":"C1","turno":"M"})
check("6. trámite duplicado bloqueado", not r.get("ok"), str(r.get("errores")))

r = req("GET", "/bitacora", SEC)
acciones = [b["accion"] for b in r.get("registros", [])]
check("   bitácora del flujo completa", all(a in acciones for a in
    ["Iniciar trámite de matrícula", "Subir voucher", "Aprobar voucher", "Aprobar foto", "Conformidad final de matrícula"]),
    str(acciones[:6]))

print("== TRÁMITES ==")
r = req("POST", "/tramites/T0003/estado", SEC, {"estado": "Aprobado"})
check("cambio turno aprobado", r.get("ok"), str(r.get("errores")))
r = req("GET", "/matriculas/MAT-2026I-003", SEC)
check("   matrícula E0003 ahora turno M (origen N)", r["registro"]["turno"] == "M" and r["registro"]["turnoOrigen"] == "N")

r = req("POST", "/tramites/T0004/requisitos/0/subir", SEC, {"dataURL": PNG, "tipoArchivo": "image/png"})
check("DNI como PNG rechazado", not r.get("ok"), str(r.get("errores")))

r = req("POST", "/tramites", SEC, {"estudiante": "E0001", "tipo": "Carné de Medio Pasaje"})
check("carné: matrícula vigente ok", r.get("ok"))
TRAM = r.get("registro", {}).get("codigo", "")
r = req("POST", f"/tramites/{TRAM}/estado", SEC, {"estado": "Aprobado"})
check("carné aprobado", r.get("ok"))
r = req("GET", f"/tramites/carne/E0001", SEC)
check("   carné emitido", r["registro"] is not None and r["registro"]["tipoEmision"] == "Renovación")

r = req("POST", "/tramites", SEC, {"estudiante": "E0005", "tipo": "Carné de Medio Pasaje"})
check("carné sin matrícula vigente → error", not r.get("ok"), str(r.get("errores")))

print("== ACADÉMICO ==")
r = req("POST", "/academico/notas-lote", DOC, {"unidad": "ADS01", "notas": [{"estudiante": "E0001", "nota": 15}, {"estudiante": "E0002", "nota": 9}]})
check("docente guarda notas", r.get("ok"), str(r.get("errores")))

r = req("GET", "/academico/notas-estudiante", EST)
check("notas bloqueadas (encuesta pendiente)", r["registro"]["bloqueado"] is True)

r = req("POST", "/academico/encuestas/ENC01/responder", EST, {"respuestas": [5, 4, 5, 4, 3]})
check("responder encuesta", r.get("ok"), str(r.get("errores")))

r = req("GET", "/academico/notas-estudiante", EST)
reg = r["registro"]
check("notas desbloqueadas + promedio", reg["bloqueado"] is False and reg["promedio"] == 15.0,
      f"promedio={reg.get('promedio')}")

r = req("POST", "/academico/encuestas/ENC01/responder", EST, {"respuestas": [1, 1, 1, 1, 1]})
check("encuesta duplicada bloqueada", not r.get("ok"))

r = req("POST", "/academico/asistencias-confirmar", EST, {"unidad": "COM01"})
check("auto-asistencia sin ventana → error", not r.get("ok"))
r = req("POST", "/academico/asistencias-confirmar", EST, {"unidad": "ADS01"})
check("auto-asistencia OK (ventana seed)", r.get("ok"), str(r.get("errores")))
r = req("POST", "/academico/asistencias-confirmar", EST, {"unidad": "ADS01"})
check("auto-asistencia 2a vez → error", not r.get("ok"))

r = req("POST", "/academico/evaluaciones", DOC, {"unidad": "ADS01", "semestre": "2026-I", "tipo": "Parcial 1", "fecha": "2026-05-20", "peso": 25})
check("evaluación upsert (mismo código EV0001)", r.get("ok") and r["registro"]["codigo"] == "EV0001")

r = req("GET", "/academico/evaluaciones-estudiante", EST)
check("evaluaciones del estudiante", r.get("ok") and len(r.get("registros", [])) > 0)

print("== SEGURIDAD ==")
r = req("GET", "/matriculas")
check("sin token → 401", not r.get("ok"))
r = req("GET", "/bitacora", EST)
check("bitácora solo Admin/Sec", not r.get("ok"))
r = req("POST", f"/pagos/{PAG}/validar-voucher", SEC, {"aprobar": True})
check("secretaría NO valida vouchers", not r.get("ok"))
r = req("GET", "/academico/cursos-docente", EST)
check("estudiante no ve cursos-docente", r.get("ok") and r.get("registros") == [])

print("== RECURSOS ==")
r = req("GET", "/recursos/silabos?curso=MAT01", EST)
check("silabo MAT01 con dataURL PDF", r.get("ok") and any(s["archivo"].startswith("data:application/pdf") for s in r["registros"]))
r = req("GET", "/recursos/cursos-externos", EST)
check("cursos externos activos (8)", len(r.get("registros", [])) == 8)
r = req("GET", "/recursos/certificados", EST)
check("certificados del estudiante vacíos", r.get("ok"))

print("== REPORTES ==")
r = req("GET", "/reportes/nomina?semestre=2026-I&carrera=CEI&ciclo=C1&turno=M", SEC)
check("nomina MINEDU", r.get("ok") and any(x["estudiante"]["codigo"] == "E0004" for x in r["registros"]))
r = req("GET", "/reportes/dashboard", ADMIN)
check("dashboard admin", r.get("ok") and r["registro"]["matriculas"]["total"] >= 4)

print()
if FALLAS:
    print(f"❌ {len(FALLAS)} FALLAS: {FALLAS}")
    sys.exit(1)
print("✅ E2E COMPLETO: TODAS LAS PRUEBAS PASARON")
