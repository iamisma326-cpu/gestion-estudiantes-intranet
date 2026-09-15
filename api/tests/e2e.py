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
r = req("POST", "/matriculas/iniciar-tramite", SEC, {"estudiante":"E0004","carrera":"DSI","ciclo":"C1","turno":"M"})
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

r = req("GET", "/matriculas/restantes?semestre=2026-I&carrera=DSI&turno=M", SEC)
check("   vacante consumida (1/24)", r["registro"]["ocupadas"] == 1, str(r["registro"]))

r = req("POST", "/matriculas/iniciar-tramite", SEC, {"estudiante":"E0004","carrera":"DSI","ciclo":"C1","turno":"M"})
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
r = req("GET", "/reportes/nomina?semestre=2026-I&carrera=DSI&ciclo=C1&turno=M", SEC)
check("nomina MINEDU", r.get("ok") and any(x["estudiante"]["codigo"] == "E0004" for x in r["registros"]))
r = req("GET", "/reportes/dashboard", ADMIN)
check("dashboard admin", r.get("ok") and r["registro"]["matriculas"]["total"] >= 4)

print()
if FALLAS:
    print(f"❌ {len(FALLAS)} FALLAS: {FALLAS}")
    sys.exit(1)
print("✅ E2E COMPLETO: TODAS LAS PRUEBAS PASARON")

print("== MODULO SOPORTE: logins nuevos ==")
SOP = tok("soporte","soporte123")
PRA = tok("71112233","71112233")
check("login soporte", bool(SOP))
check("login practicante", bool(PRA))

print("== MODULO SOPORTE: panel ==")
r = req("GET","/soporte/panel",SOP)
check("panel soporte métricas", r.get("ok") and r["registro"]["equipos_total"]==12, r.get("registro",{}).get("equipos_total"))

print("== MODULO SOPORTE: reservas ==")
r = req("GET","/reservas/equipos-disponibles?fecha=2026-12-01&horaInicio=10:00&horaFin=12:00",EST)
check("equipos disponibles", r.get("ok") and any(x["codigo"]=="LAP-0001" for x in r.get("registros",[])))
r = req("POST","/reservas",EST,{"equipo":"LAP-0001","fecha":"2026-12-01","horaInicio":"10:00","horaFin":"12:00","motivo":"E2E"})
check("crear reserva", r.get("ok") and r.get("registro",{}).get("codigo","").startswith("RES-"), r)
RES = r.get("registro",{}).get("codigo","")
r = req("POST","/reservas",EST,{"equipo":"LAP-0001","fecha":"2026-12-01","horaInicio":"11:00","horaFin":"13:00"})
check("solapamiento rechazado", not r.get("ok"))
r = req("POST",f"/reservas/{RES}/estado",EST,{"estado":"Aprobada"})
check("estudiante NO aprueba", not r.get("ok"))
r = req("POST",f"/reservas/{RES}/estado",PRA,{"estado":"Aprobada"})
check("practicante aprueba", r.get("ok"))
r = req("POST",f"/reservas/{RES}/estado",PRA,{"estado":"Devuelta"})
check("devolución registrada", r.get("ok"))

print("== MODULO SOPORTE: incidencias ==")
r = req("POST","/incidencias",DOC,{"equipo":"EQ-0001","tipo":"Software","gravedad":"Media","descripcion":"E2E: falla de prueba"})
check("docente reporta incidencia", r.get("ok"))
INC = r.get("registro",{}).get("codigo","")
r = req("GET","/incidencias",EST)
check("estudiante solo ve las suyas", all(x["codigo"]!=INC for x in r.get("registros",[])))
r = req("POST",f"/incidencias/{INC}/asignar",PRA)
check("practicante toma incidencia", r.get("ok"))
r = req("POST",f"/incidencias/{INC}/resolver",PRA,{"solucion":"E2E: solución de prueba"})
check("incidencia resuelta", r.get("ok"))
r = req("GET","/incidencias",SOP)
check("soporte ve todas", any(x["codigo"]==INC for x in r.get("registros",[])))

print("== MODULO SOPORTE: proyectos ==")
PDF = "data:application/pdf;base64,JVBERi0xLjQgMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqIHRyYWlsZXI8PC9Sb290IDEgMCBSPj4="
r = req("POST","/proyectos",EST,{"titulo":"Proyecto E2E","descripcion":"Prueba integral","carrera":"CEI","semestre":"2026-I","categorias":["Web"],"dataURL":PDF,"nombreArchivo":"e2e.pdf"})
check("estudiante publica proyecto", r.get("ok"))
PRJ = r.get("registro",{}).get("codigo","")
r = req("GET",f"/proyectos/{PRJ}",DOC)
check("no público antes de aprobar", not r.get("ok"))
r = req("POST",f"/proyectos/{PRJ}/estado",EST,{"estado":"Publicado"})
check("estudiante NO aprueba proyecto", not r.get("ok"))
r = req("POST",f"/proyectos/{PRJ}/estado",SEC,{"estado":"Publicado"})
check("secretaría aprueba proyecto", r.get("ok"))
r = req("GET",f"/proyectos/{PRJ}",DOC)
check("docente ve proyecto publicado", r.get("ok") and r["registro"]["vistas"]==1)
r = req("GET",f"/proyectos/{PRJ}/descargar",DOC)
check("descarga de proyecto", r.get("ok") and r["dataUrl"].startswith("data:application/pdf"))

print("== MODULO SOPORTE: alta practicante (persona+usuario 3NF) ==")
r = req("POST","/soporte/practicantes",SOP,{"apellidos":"E2E Prac","nombres":"Test","dni":"71234599","correo":"e2e@t.pe","area":"Soporte Técnico","horarioEntrada":"08:00","horarioSalida":"13:00","estado":"Activo"})
check("crear practicante", r.get("ok"), r)
PRC = r.get("registro",{}).get("codigo","")
import json as _j
r2 = req("POST","/login",cuerpo={"usuario":"71234599","clave":"71234599"})
check("login del practicante creado", r2.get("ok") and r2["usuario"]["rol"]=="Practicante")
r = req("GET","/soporte/equipos",EST)
check("estudiante lee inventario", r.get("ok") and len(r.get("registros",[]))>=12)
r = req("POST","/soporte/equipos",EST,{"codigo":"X","tipoEquipo":"LAP","nombre":"no"})
check("estudiante NO escribe inventario", not r.get("ok"))

print("== MODULO PRACTICAS (labcontrol-style): asistencias, justificaciones, emergencias, préstamos ==")
PRAC = req("POST","/login",cuerpo={"usuario":"71112233","clave":"71112233"})["token"]
JEF  = req("POST","/login",cuerpo={"usuario":"soporte","clave":"soporte123"})["token"]

# panel del practicante con sus métricas
r = req("GET","/practicas/panel",PRAC)
check("panel practicante", r.get("ok") and r["registro"]["mis_asistencias"] >= 1 and "mi_asistencia_hoy" in r["registro"])
r = req("GET","/practicas/mi-perfil",PRAC)
check("mi perfil", r.get("ok") and r["registro"]["codigo"] == "P001")

# marcar entrada duplicada HOY (seed ASP-0004 ya tiene entrada) → bloqueado
r = req("POST","/practicas/asistencia/x/marcar",PRAC,{"accion":"entrada"})
check("entrada duplicada bloqueada", not r.get("ok") and "Ya registró" in r["errores"][0])
# marcar salida → ok, y estado Salida (antes de horario de salida del seed 15:00 en hora real podría variar)
r = req("POST","/practicas/asistencia/x/marcar",PRAC,{"accion":"salida"})
check("salida registrada", r.get("ok") and r["registro"]["estado"] in ("Salida","Completa"))
# salida duplicada → bloqueada
r = req("POST","/practicas/asistencia/x/marcar",PRAC,{"accion":"salida"})
check("salida duplicada bloqueada", not r.get("ok"))
r = req("POST","/practicas/asistencia/x/marcar",JEF,{"accion":"entrada"})
check("jefe NO marca con la API del practicante", not r.get("ok"))

# justificaciones: crear + jefe aprueba + duplicada por fecha
r = req("POST","/practicas/justificaciones",PRAC,{"tipo":"Tardanza","fechaFalta":"2026-09-02","motivo":"Tráfico en la Av. Argentina, llegué 15 min tarde"})
check("justificación creada", r.get("ok"))
JUS2 = r.get("registro",{}).get("codigo","")
r = req("POST","/practicas/justificaciones",PRAC,{"tipo":"Tardanza","fechaFalta":"2026-09-02","motivo":"otra vez mismo día"})
check("justificación duplicada por fecha bloqueada", not r.get("ok"))
r = req("POST",f"/practicas/justificaciones/{JUS2}/revisar",JEF,{"estado":"Aprobada"})
check("jefe aprueba justificación", r.get("ok"))
r = req("POST",f"/practicas/justificaciones/{JUS2}/revisar",JEF,{"estado":"Rechazada"})
check("revisión doble bloqueada", not r.get("ok"))
r = req("POST","/practicas/justificaciones",PRAC,{"tipo":"Tardanza","fechaFalta":"2026-09-01","motivo":"corto"})
check("motivo corto rechazado", not r.get("ok"))

# emergencias: crear en fecha distinta simulando (usar la de seed AEM-0003 hoy), jefe valida
r = req("GET","/practicas/emergencias",JEF)
EMG = next((x["codigo"] for x in r.get("registros",[]) if x["estado"]=="Pendiente"), None)
check("jefe ve emergencias pendientes", EMG is not None)
r = req("POST",f"/practicas/emergencias/{EMG}/validar",PRAC,{"estado":"Validada"})
check("practicante NO valida emergencia", not r.get("ok"))
r = req("POST",f"/practicas/emergencias/{EMG}/validar",JEF,{"estado":"Validada"})
check("jefe valida emergencia", r.get("ok"))

# préstamos: LAP-0001 activo (seed PRE-0002) → doble préstamo bloqueado; LAP-0002 libre → ok; devolución
r = req("POST","/practicas/prestamos",JEF,{"equipo":"LAP-0001","estudiante":"E0001","observaciones":"doble"})
check("doble préstamo bloqueado", not r.get("ok") and "préstamo activo" in r["errores"][0])
r = req("POST","/practicas/prestamos",PRAC,{"equipo":"LAP-0002","estudiante":"E0001","observaciones":"e2e"})
check("préstamo registrado", r.get("ok"))
PRE2 = r.get("registro",{}).get("codigo","")
r = req("POST",f"/practicas/prestamos/{PRE2}/devolver",JEF,{})
check("devolución registrada", r.get("ok"))
r = req("POST",f"/practicas/prestamos/{PRE2}/devolver",JEF,{})
check("devolución doble bloqueada", not r.get("ok"))
r = req("POST","/practicas/prestamos",PRAC,{"equipo":"PRO-0001","estudiante":"E0001","observaciones":"no prestar proyector"})
# PRO-0001 es prestable en el seed → este préstamo SÍ se permite; lo devolvemos para no dejar ruido
if r.get("ok"):
    req("POST",f"/practicas/prestamos/{r['registro']['codigo']}/devolver",JEF,{})

# practicante ve solo lo suyo; jefe ve todo
r = req("GET","/practicas/justificaciones",PRAC)
check("practicante solo ve sus justificaciones", r.get("ok") and all(x["practicante"]=="P001" for x in r["registros"]))
r = req("GET","/practicas/asistencias",JEF)
check("jefe ve todas las asistencias", r.get("ok") and len(r["registros"]) >= 1)
r = req("GET","/practicas/prestamos",JEF)
check("jefe ve préstamos con alumno legible", r.get("ok") and all("estudianteNombre" in x for x in r["registros"]))

print("== EGRESADOS: detección, confirmación (egresado = ESTADO, no rol), seguimiento, inserción ==")
# preparar candidato pleno E0012 directo por BD (la prueba es de DETECCIÓN, no de matrícula):
# matrícula vigente en CON (carrera de 1 unidad CON01) + nota aprobada
import subprocess as _sp
_sp.run(["mariadb","-u","root","gestion_estudiantes","-e",
    "INSERT INTO matriculas (codigo,semestre,estudiante,carrera,ciclo,turno,tipo,condicion,estado,etapa,voucher_ok,foto_ok,fecha) VALUES ('MAT-E2E','2026-I','E0012','CON','C1','M','TM1','Ingresante','Matriculado','Matriculado',1,1,CURDATE()) ON DUPLICATE KEY UPDATE estado='Matriculado', etapa='Matriculado'; "
    "INSERT INTO notas (codigo,estudiante,unidad,semestre,nota,estado,veces) VALUES ('NT-E2E1','E0012','CON01','2026-I',16,'Aprobado',1) ON DUPLICATE KEY UPDATE nota=16, estado='Aprobado';"],
    capture_output=True, text=True)
r = req("GET","/egresados/candidatos",SEC)
cand = next((c for c in r.get("registros",[]) if c["estudiante"]=="E0012" and c["listo"]), None)
check("detección automática del candidato pleno", cand is not None, r)
r = req("GET","/egresados/candidatos",EST)
check("estudiante NO ve candidatos", not r.get("ok"))
r = req("POST","/egresados/E0012/confirmar",DOC,{})
check("docente NO confirma egreso", not r.get("ok"))
r = req("POST","/egresados/E0012/confirmar",SEC,{"obs":"E2E: culminó CON"})
check("secretaría confirma egreso", r.get("ok"), r)
r = req("POST","/egresados/E0012/confirmar",SEC,{})
check("doble confirmación bloqueada", not r.get("ok"))
# egresado = ESTADO: E0012 no tiene usuario en el seed → sin flip; el egreso queda registrado
r = req("GET","/egresados",SEC)
check("egreso registrado en lista", any(x["estudiante"]=="E0012" for x in r.get("registros",[])))
# la egresada demo entra con SU usuario de siempre (rol Estudiante, flag egresado)
LGR = req("POST","/login",cuerpo={"usuario":"71893456","clave":"71893456"})
check("egresada login con rol Estudiante", LGR.get("ok") and LGR["usuario"]["rol"]=="Estudiante", LGR)
check("login expone flag egresado", LGR.get("ok") and LGR["usuario"].get("egresado") is True, LGR)
EGR = LGR["token"]
r = req("GET","/me",EGR)
check("/me también expone flag egresado", r.get("ok") and r["usuario"].get("egresado") is True, r)
r = req("GET","/egresados/mi-situacion",EGR)
check("egresada ve su situación", r.get("ok") and r["registro"]["codigo"]=="EGR-0001")
r = req("GET","/egresados/mi-situacion",SEC)
check("secretaría no usa mi-situacion (403 por sin egreso)", not r.get("ok"))
r = req("POST","/egresados/seguimiento",EGR,{"situacion":"Trabajando"})
check("Trabajando sin empresa rechazado", not r.get("ok"))
r = req("POST","/egresados/seguimiento",EGR,{"situacion":"Trabajando","empresa":"E2E SAC","cargo":"Analista","fechaIngreso":"2026-09-10","rangoSalarial":"S/1000-2500","relacionCarrera":"Sí","comentario":"e2e reporte","fecha":"2026-09-08"})
check("egresada auto-reporta Trabajando", r.get("ok"), r)
r = req("POST","/egresados/seguimiento",EGR,{"situacion":"Buscando","fecha":"2030-01-01"})
check("fecha futura rechazada", not r.get("ok"))
r = req("GET","/egresados/seguimiento",EGR)
check("egresada solo ve SUS reportes", r.get("ok") and all(x["estudiante"]=="E0002" for x in r["registros"]))
r = req("GET","/egresados/seguimiento",SEC)
check("secretaría ve todos los reportes", r.get("ok") and any(x["estudiante"]=="E0002" for x in r["registros"]) and any(x["estudiante"]=="E0005" for x in r["registros"]))
r = req("GET","/egresados/panel",SEC)
p = r.get("registro",{})
check("panel de inserción", r.get("ok") and p.get("egresados_total",0)>=2 and "tasa_insercion" in p and "dias_promedio_primer_empleo" in p)
check("tasa de inserción calculada", p.get("tasa_insercion",0) > 0)
# aviso a la AUDIENCIA 'Egresado' llega por EXISTS(egresos), no por rol
r = req("GET","/avisos/buzon",EGR)
check("aviso de la audiencia Egresados en su buzón", r.get("ok") and any(x["titulo"].startswith("Carrera de egresados") for x in r.get("registros",[])), r)

print("== BUZÓN DE AVISOS: envío por rol, aislamiento, lectura individual, stats ==")
# secretaría envía aviso al rol Docente
r = req("POST","/avisos",SEC,{"titulo":"E2E: coordinación","mensaje":"Reunión el viernes 10am","categoria":"Académico","rolDestino":"Docente"})
check("secretaría envía aviso a rol Docente", r.get("ok") and r["registro"]["entregas"]>=1, r)
AVI = r["registro"]["codigo"] if r.get("ok") else "AVI-E2E"
# docente lo ve; practicante NO (aislamiento)
r = req("GET","/avisos/buzon",DOC)
check("docente ve el aviso en su buzón", any(x["codigo"]==AVI for x in r.get("registros",[])))
r = req("GET","/avisos/buzon",PRA)
check("practicante NO ve el aviso del docente", not any(x["codigo"]==AVI for x in r.get("registros",[])))
# campana del docente y marcar leída
r = req("GET","/avisos/buzon/no-leidas",DOC)
antes = r["registro"]["noLeidas"] if r.get("ok") else 0
check("conteo no-leídas para campana", r.get("ok") and antes>=1, r)
r = req("POST",f"/avisos/buzon/{AVI}/leer",DOC)
check("docente marca aviso leído", r.get("ok"), r)
r = req("GET","/avisos/buzon/no-leidas",DOC)
check("badge baja tras leer", r.get("ok") and r["registro"]["noLeidas"]==antes-1, r)
# no puede marcar la lectura ajena
r = req("POST",f"/avisos/buzon/{AVI}/leer",PRA)
check("marcar lectura ajena bloqueado", not r.get("ok"))
# estudiante no puede enviar
r = req("POST","/avisos",EST,{"titulo":"x","mensaje":"y","categoria":"Informativo"})
check("estudiante NO puede enviar avisos", not r.get("ok"))
# fan-out con destinatario inexistente → rollback
r = req("POST","/avisos",SEC,{"titulo":"t","mensaje":"m","categoria":"Informativo","destinatarios":["U9999"]})
check("destinatario inexistente rechazado (rollback)", not r.get("ok"))
# stats de lectura
r = req("GET","/avisos",SEC)
av = next((x for x in r.get("registros",[]) if x["codigo"]==AVI), None)
check("stats % leídos del aviso", av is not None and av["leidas"]==1 and av["entregas"]>=1, av)
# retirar aviso
r = req("DELETE",f"/avisos/{AVI}",SEC)
check("secretaría retira el aviso", r.get("ok"), r)
r = req("GET","/avisos/buzon",DOC)
check("aviso retirado fuera del buzón", not any(x["codigo"]==AVI for x in r.get("registros",[])))

print("== EXPEDIENTES DE EGRESADOS ==")
EG = tok("71893456","71893456")   # egresada demo E0002 (María Flores)
check("login egresada", bool(EG))
# listar: Secretaría ve los 4 del seed
r = req("GET","/expedientes",SEC)
check("secretaría lista expedientes seed (4)", r.get("ok") and len(r.get("registros",[]))==4, r)
# el estudiante egresado (E0002 = María Flores) SOLO ve los suyos
r = req("GET","/expedientes",EG)
check("egresada solo ve su expediente", r.get("ok") and all(x["estudiante"]=="E0002" for x in r.get("registros",[])), r)
# DNI llega por la vista (JOIN a personas, sin duplicar la 3NF)
exp1 = next((x for x in r.get("registros",[]) if x["codigo"]=="EXP-0001"), None)
check("vista sirve el DNI del alumno", exp1 is not None and exp1.get("dni")=="71893456", exp1)
# docente no gestiona expedientes
r = req("GET","/expedientes",DOC)
check("docente NO gestiona expedientes", not r.get("ok"))
# abrir expediente: estudiante con expediente vigente → 409 con mensaje claro
r = req("POST","/expedientes",SEC,{"estudiante":"E0002","carrera":"CON"})
check("expediente vigente duplicado rechazado", not r.get("ok") and "EXP-0001" in str(r.get("errores",[])), r)
# abrir expediente NUEVO: egresada E0002 de otra carrera (ADM sin expediente)
r = req("POST","/expedientes",SEC,{"estudiante":"E0002","carrera":"ADM"})
EXP = r.get("registro",{}).get("codigo","")
check("abrir expediente nuevo (E0002/ADM)", r.get("ok") and EXP.startswith("EXP-"), r)
check("expediente abre con 6 requisitos del catálogo", r.get("ok") and r["registro"]["requisitos"]==6, r)
# el alumno no ve un expediente AJENO (EXP-0002 es de E0005)
r = req("GET","/expedientes/EXP-0002",EG)
check("alumno no puede ver expediente ajeno", not r.get("ok"))
# pero SÍ ve el suyo (el nuevo de ADM que acaba de abrirse)
r = req("GET",f"/expedientes/{EXP}",EG)
check("alumno ve su propio expediente", r.get("ok") and r.get("registro",{}).get("estudiante")=="E0002", r)
# secretaría SÍ evalúa los requisitos de su rol (documentos)
r = req("GET",f"/expedientes/{EXP}",SEC)
check("detalle con requisitos aplanados", r.get("ok") and len(r.get("requisitos",[]))==6, r)
# secretaría valida los 4 documentos de su rol
for rq in ["RQ01","RQ02","RQ03","RQ04"]:
    req("POST",f"/expedientes/{EXP}/requisitos/{rq}/evaluar",SEC,{"estado":"Validado"})
# secretaría NO evalúa requisitos de Tesorería (delegación por catálogo)
r = req("POST",f"/expedientes/{EXP}/requisitos/RQ05/evaluar",SEC,{"estado":"Validado"})
check("secretaría NO evalúa requisito de Tesorería", not r.get("ok"))
# tesorería SÍ evalúa el voucher
r = req("POST",f"/expedientes/{EXP}/requisitos/RQ05/evaluar",TES,{"estado":"Validado"})
check("tesorería evalúa el voucher (RQ05)", r.get("ok"), r)
# observación obligatoria si el estado es Observado
r = req("POST",f"/expedientes/{EXP}/requisitos/RQ06/evaluar",TES,{"estado":"Observado"})
check("observación obligatoria al observar", not r.get("ok"))
r = req("POST",f"/expedientes/{EXP}/requisitos/RQ06/evaluar",TES,{"estado":"Observado","observacion":"Adeudo de laboratorio: enviar voucher por correo"})
check("observar con texto ok", r.get("ok"), r)
# trigger: expediente pasa a Observado
r = req("GET",f"/expedientes/{EXP}",SEC)
check("expediente Observado por trigger (alguno Observado)", r.get("registro",{}).get("estadoGeneral")=="Observado", r)
# reabrir requisito observado → vuelve a Pendiente y expediente a En revisión
r = req("POST",f"/expedientes/{EXP}/requisitos/RQ06/pendiente",TES,{})
check("reabrir requisito a Pendiente", r.get("ok"), r)
check("tras reabrir queda En revisión", r.get("registro",{}).get("estadoGeneral")=="En revisión", r)
# validar el último → Completo por trigger
r = req("POST",f"/expedientes/{EXP}/requisitos/RQ06/evaluar",TES,{"estado":"Validado"})
check("validar último requisito", r.get("ok"), r)
check("expediente COMPLETO por trigger (todos validados)", r.get("registro",{}).get("estadoGeneral")=="Completo", r)
# completado permite abrir OTRO expediente de la misma carrera (uq solo vigentes)
r = req("POST","/expedientes",SEC,{"estudiante":"E0002","carrera":"ADM"})
check("nuevo expediente tras completar el anterior", r.get("ok"), r)
EXP2 = r.get("registro",{}).get("codigo","")
# eliminar (CASCADE retira requisitos)
r = req("DELETE",f"/expedientes/{EXP2}",SEC)
check("secretaría elimina expediente", r.get("ok"), r)
r = req("GET","/expedientes",SEC)
check("eliminado fuera del listado", not any(x["codigo"]==EXP2 for x in r.get("registros",[])))
# estudiante no abre ni elimina
r = req("POST","/expedientes",EG,{"estudiante":"E0002","carrera":"CON"})
check("estudiante NO abre expedientes", not r.get("ok"))
r = req("DELETE",f"/expedientes/{EXP}",EG)
check("estudiante NO elimina expedientes", not r.get("ok"))

print("== ALINEACIÓN TUPA 2026 / PEI 2026-2031 / RI ==")
# --- carreras: malla nueva vigente, antigua sin ingreso ---
r = req("GET","/carreras",SEC)
regs = r.get("registros",[]) if r.get("ok") else []
d = {c["codigo"]: c for c in regs}
check("carreras DSI y GA creadas (PEI 1.4)", "DSI" in d and "GA" in d, regs)
check("CEI/ADM ya no admiten ingreso", d.get("CEI",{}).get("admiteIngreso") in (False,0,"0") and d.get("ADM",{}).get("admiteIngreso") in (False,0,"0"), d.get("CEI"))
check("CON sigue admitiendo ingreso", d.get("CON",{}).get("admiteIngreso") in (True,1,"1"), d.get("CON"))
check("DSI declara su predecesora CEI", d.get("DSI",{}).get("carreraPredecesora")=="CEI", d.get("DSI"))
check("GA declara su predecesora ADM", d.get("GA",{}).get("carreraPredecesora")=="ADM", d.get("GA"))

# --- gate de admisión en iniciar-tramite ---
r = req("POST","/matriculas/iniciar-tramite",SEC,{"estudiante":"E0009","carrera":"CEI","ciclo":"C1","turno":"M"})
check("nuevo ingreso en CEI RECHAZADO (malla antigua)", not r.get("ok") and "PEI" in str(r.get("errores",[])), r)
r = req("POST","/matriculas/iniciar-tramite",SEC,{"estudiante":"E0009","carrera":"ADM","ciclo":"C1","turno":"M"})
check("nuevo ingreso en ADM RECHAZADO (malla antigua)", not r.get("ok"), r)

# --- turnos reales del RI ---
r = req("GET","/turnos",SEC)
tts = {t["codigo"]: t for t in (r.get("registros",[]) if r.get("ok") else [])}
check("turnos Diurno/Nocturno con horario del RI", tts.get("M",{}).get("nombre")=="Diurno" and "08:10" in str(tts.get("M",{}).get("horario")), tts.get("M"))

# --- TUPA: precios y plazos oficiales ---
r = req("GET","/conceptosPago",SEC)
cps = {c["codigo"]: c for c in (r.get("registros",[]) if r.get("ok") else [])}
check("matrícula ingresante S/200 (TUPA 4.1)", float(cps.get("CT07",{}).get("monto",0))==200.0, cps.get("CT07"))
check("reserva de matrícula S/30 (TUPA 4.8)", float(cps.get("CT13",{}).get("monto",0))==30.0, cps.get("CT13"))
check("traslado externo S/250 (TUPA 3.3)", float(cps.get("CT06",{}).get("monto",0))==250.0, cps.get("CT06"))
check("expedición de título S/250 (TUPA 17.1)", float(cps.get("CT42",{}).get("monto",0))==250.0, cps.get("CT42"))
check("certificado 6 semestres 2ª vez S/180 (TUPA 12.3)", float(cps.get("CT30",{}).get("monto",0))==180.0, cps.get("CT30"))
check("CP01 actualizado a S/200 (TUPA real, no S/80)", float(cps.get("CP01",{}).get("monto",0))==200.0, cps.get("CP01"))

# --- trámite TUPA con ficha completa (precio + fecha límite) ---
r = req("POST","/tramites",SEC,{"estudiante":"E0005","tipo":"Constancia de egresado"})
TR = r.get("registro",{}) if r.get("ok") else {}
check("trámite TUPA creado (Constancia de egresado)", r.get("ok") and TR.get("codigo","").startswith("T"), r)
check("trámite trae precio TUPA S/60", TR.get("precio")==60.0, TR)
check("trámite trae código TUPA 11.5", TR.get("codigoTupa")=="11.5", TR)
check("trámite trae autoridad TUPA", TR.get("autoridad")=="Secretaría Académica", TR)
check("trámite trae fecha límite (15 días hábiles)", TR.get("fechaLimite") is not None, TR)
check("trámite muestra días restantes", isinstance(TR.get("diasRestantes"), int) and TR.get("diasRestantes",0)>=0, TR)
if TR.get("codigo"):
    req("DELETE","/tramites/"+TR["codigo"],SEC) if False else None

# --- RI Art. 83: nota mínima 13 para aprobar (por API, curso del docente ADS01) ---
r = req("POST","/academico/notas-lote",DOC,{"unidad":"ADS01","notas":[{"estudiante":"E0002","nota":12},{"estudiante":"E0002","nota":15}]})
check("docente guarda notas 12 y 15", r.get("ok"), r)
import subprocess as _sp
chk = _sp.run(["mariadb","-u","root","gestion_estudiantes","-e",
  "SELECT COUNT(*) AS malos FROM notas WHERE nota < 13 AND estado='Aprobado'; SELECT estado FROM notas WHERE estudiante='E0002' AND unidad='ADS01' AND nota=15;"],
  capture_output=True, text=True).stdout
malos = chk.splitlines()[1].strip() if len(chk.splitlines()) > 1 else "x"
check("ninguna nota <13 queda Aprobado (Art. 83)", malos == "0", chk)
check("nota 15 queda Aprobado (Art. 83)", "Aprobado" in chk, chk)

# --- reserva TUPA 4.8 + RI Art. 38 (máx 4 consecutivas) sobre trámite nuevo ---
r = req("POST","/matriculas/iniciar-tramite",SEC,{"estudiante":"E0009","carrera":"DSI","ciclo":"C1","turno":"M"})
MATLIB = r.get("registro",{}).get("codigo","") if r.get("ok") else ""
check("trámite nuevo en DSI para reserva", MATLIB.startswith("MAT-"), r)
r = req("POST",f"/matriculas/{MATLIB}/reservar",SEC,{})
check("reserva de matrícula (TUPA 4.8)", r.get("ok") and r.get("registro",{}).get("estado")=="Reservada", r)
r = req("POST",f"/matriculas/{MATLIB}/reservar",SEC,{})
check("reserva duplicada rechazada", not r.get("ok"))

# --- bandeja por-liberar (RI Art. 24) ---
r = req("GET","/matriculas/por-liberar",SEC)
check("bandeja de vacantes por liberar accesible", r.get("ok"), r)
r = req("GET","/matriculas/por-liberar",EST)
check("estudiante NO ve bandeja por-liberar", not r.get("ok"))
