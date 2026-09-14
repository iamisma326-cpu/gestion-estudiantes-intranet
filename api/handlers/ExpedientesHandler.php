<?php
/* ExpedientesHandler.php — expedientes de egresados (2026-09-14).
   La diferencia clave vs el módulo de trámites: cada requisito del catálogo
   declara su ROL AUTORIZADO (requisitos_catalogo.rol_autorizado) — el voucher
   lo evalúa Tesorería, el DNI Secretaría. El estado general NUNCA se toca a
   mano: lo deriva trg_expdet_estado en la BD (todos Validado→Completo,
   alguno Observado→Observado, ninguno evaluado→Pendiente, resto→En revisión).
   Rutas (prefijo /expedientes):
   GET    /expedientes                                  → Sec/Admin/Tes: todos; Estudiante: solo los suyos
   GET    /expedientes/{cod}                            → cabecera (vw_expedientes: DNI por JOIN) + requisitos
   POST   /expedientes                                  → abrir {estudiante, carrera, fechaApertura?} (Sec/Admin)
   POST   /expedientes/{cod}/requisitos/{rq}/evaluar   → {estado: Validado|Observado, observacion} (ROL AUTORIZADO)
   POST   /expedientes/{cod}/requisitos/{rq}/pendiente → volver a Pendiente (ROL AUTORIZADO)
   DELETE /expedientes/{cod}                            → eliminar (CASCADE retira requisitos) (Sec/Admin) */

final class ExpedientesHandler
{
    public static function manejar(string $metodo, array $resto): void
    {
        $cod = $resto[0] ?? '';
        /* rutas anidadas: {cod}/requisitos/{rq}/{accion} — sufijo en $resto[3] */
        if (($resto[1] ?? '') === 'requisitos') {
            if ($metodo !== 'POST') Responder::error(['Ruta no encontrada'], 404);
            $rq = $resto[2] ?? '';
            $accion = $resto[3] ?? '';
            if ($accion === 'evaluar')   { self::evaluar($cod, $rq); return; }
            if ($accion === 'pendiente') { self::pendiente($cod, $rq); return; }
            Responder::error(['Ruta no encontrada'], 404);
        }
        if ($metodo === 'GET'    && $cod === '') { self::listar(); return; }
        if ($metodo === 'GET'    && $cod !== '') { self::detalle($cod); return; }
        if ($metodo === 'POST'   && $cod === '') { self::abrir(); return; }
        if ($metodo === 'DELETE' && $cod !== '') { self::eliminar($cod); return; }
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ================= permisos ================= */

    /** ¿El usuario puede evaluar este requisito? Administrador siempre;
     *  cualquier otro rol solo si coincide con rol_autorizado del catálogo. */
    private static function puedeEvaluar(array $u, string $rolAutorizado): bool
    {
        if (Auth::esRol($u, 'Administrador')) return true;
        return $u['rol'] === $rolAutorizado;
    }

    private static function esGestion(array $u): bool
    {
        return Auth::esRol($u, 'Administrador', 'Secretaría', 'Tesorería');
    }

    /* ================= 1) listar ================= */

    private static function listar(): void
    {
        $u = Auth::requiere();
        if (Auth::esRol($u, 'Estudiante')) {
            $est = Auth::estudianteDeUsuario($u);
            $filas = $est
                ? Database::filas('SELECT * FROM vw_expedientes WHERE estudiante = ? ORDER BY fecha_apertura DESC, codigo', [$est])
                : [];
            Responder::lista(array_map(fn($f) => self::cabeceraJs($f), $filas));
            return;
        }
        if (!self::esGestion($u)) Responder::error(['Su rol no gestiona expedientes'], 403);
        $filas = Database::filas('SELECT * FROM vw_expedientes ORDER BY fecha_apertura DESC, codigo');
        Responder::lista(array_map(fn($f) => self::cabeceraJs($f), $filas));
    }

    /* ================= 2) detalle (cabecera + requisitos) ================= */

    private static function detalle(string $cod): void
    {
        $u = Auth::requiere();
        $cab = Database::fila('SELECT * FROM vw_expedientes WHERE codigo = ?', [$cod]);
        if (!$cab) Responder::error(['Expediente no encontrado'], 404);
        /* el alumno solo ve SU expediente */
        if (Auth::esRol($u, 'Estudiante')) {
            $mio = Auth::estudianteDeUsuario($u);
            if ($cab['estudiante'] !== $mio) Responder::error(['No tiene acceso a este expediente'], 403);
        }
        self::responderDetalle($cod);
    }

    /* ================= 3) abrir (Sec/Admin) ================= */

    private static function abrir(): void
    {
        $u = Auth::requiereRol(['Administrador', 'Secretaría']);
        $datos = Responder::cuerpo();
        $datos['estudiante']     = $datos['estudiante']     ?? '';
        $datos['carrera']        = $datos['carrera']        ?? '';
        $datos['fechaApertura']  = $datos['fechaApertura']  ?? date('Y-m-d');
        if ($datos['fechaApertura'] > date('Y-m-d')) {
            Responder::error(['La fecha de apertura no puede ser futura']);
        }
        $res = Validador::validar('expedientes', $datos);
        if (!$res['ok']) Responder::error($res['errores']);

        /* un expediente VIGENTE por (estudiante, carrera) — mensaje claro
           (la BD también lo exige con uq_exp_vigente, pero el usuario merece
           saber cuál es el abierto) */
        $vigente = Database::fila(
            "SELECT codigo FROM expedientes
              WHERE estudiante = ? AND carrera = ? AND estado_general <> 'Completo'",
            [$datos['estudiante'], $datos['carrera']]
        );
        if ($vigente) {
            Responder::error(['Ya existe un expediente abierto de esa carrera para el estudiante (' . $vigente['codigo'] . ')'], 409);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('expedientes');   /* se une a la transacción abierta */
            $pdo->prepare('INSERT INTO expedientes (codigo, estudiante, carrera, fecha_apertura) VALUES (?,?,?,?)')
                ->execute([$codigo, $datos['estudiante'], $datos['carrera'], $datos['fechaApertura']]);

            /* fan-out: un detalle Pendiente por cada requisito ACTIVO del catálogo
               (el trigger deriva el estado general → Pendiente) */
            $st = $pdo->prepare(
                "INSERT INTO expedientes_detalle (expediente, requisito, estado)
                 SELECT ?, codigo, 'Pendiente' FROM requisitos_catalogo WHERE activo = 1"
            );
            $st->execute([$codigo]);
            $n = $st->rowCount();
            if ($n === 0) throw new RuntimeException('El catálogo de requisitos está vacío: agregue requisitos activos primero');

            Bitacora::registrar('Abrir expediente', $codigo . ' — ' . $datos['estudiante'] . ' / ' . $datos['carrera'] . ' (' . $n . ' requisitos)');
            $pdo->commit();
            Responder::ok(['registro' => ['codigo' => $codigo, 'requisitos' => $n]]);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            Responder::error(['No se pudo abrir el expediente (¿estudiante o carrera válidos?)'], 409);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            Responder::error([$e->getMessage()], 409);
        }
    }

    /* ================= 4) evaluar requisito (ROL AUTORIZADO) ================= */

    private static function evaluar(string $cod, string $rq): void
    {
        $u = Auth::requiere();
        $d = self::detalleRequisito($cod, $rq);
        if (!$d) Responder::error(['Requisito no encontrado en el expediente'], 404);
        if (!self::puedeEvaluar($u, $d['rol_autorizado'])) {
            Responder::error(['Solo ' . $d['rol_autorizado'] . ' evalúa este requisito'], 403);
        }
        $cuerpo = Responder::cuerpo();
        $estado = (string)($cuerpo['estado'] ?? '');
        if (!in_array($estado, ['Validado', 'Observado'], true)) {
            Responder::error(['El estado debe ser Validado u Observado']);
        }
        $obs = Validador::limpiar((string)($cuerpo['observacion'] ?? ''));
        if ($estado === 'Observado' && $obs === '') {
            Responder::error(['Indique la observación: qué falta o qué debe corregir el alumno']);
        }
        $n = Database::ejecutar(
            'UPDATE expedientes_detalle
                SET estado = ?, observacion = ?, evaluado_por = ?, evaluado_en = NOW()
              WHERE expediente = ? AND requisito = ?',
            [$estado, $obs !== '' ? $obs : null, $u['codigo'], $cod, $rq]
        );
        if ($n === 0) Responder::error(['Requisito no encontrado en el expediente'], 404);
        Bitacora::registrar('Evaluar requisito de expediente', $cod . ' / ' . $rq . ' → ' . $estado);
        self::responderDetalle($cod);   /* devuelve el expediente con el estado ya derivado */
    }

    /* ================= 5) volver requisito a Pendiente ================= */

    private static function pendiente(string $cod, string $rq): void
    {
        $u = Auth::requiere();
        $d = self::detalleRequisito($cod, $rq);
        if (!$d) Responder::error(['Requisito no encontrado en el expediente'], 404);
        if (!self::puedeEvaluar($u, $d['rol_autorizado'])) {
            Responder::error(['Solo ' . $d['rol_autorizado'] . ' evalúa este requisito'], 403);
        }
        /* el CHECK exige anular la coherencia: Pendiente va sin evaluador/fecha */
        $n = Database::ejecutar(
            "UPDATE expedientes_detalle
                SET estado = 'Pendiente', observacion = NULL, evaluado_por = NULL, evaluado_en = NULL
              WHERE expediente = ? AND requisito = ?",
            [$cod, $rq]
        );
        if ($n === 0) Responder::error(['Requisito no encontrado en el expediente'], 404);
        Bitacora::registrar('Reabrir requisito de expediente', $cod . ' / ' . $rq . ' → Pendiente');
        self::responderDetalle($cod);
    }

    /* ================= 6) eliminar (Sec/Admin) ================= */

    private static function eliminar(string $cod): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $existe = Database::fila('SELECT codigo FROM expedientes WHERE codigo = ?', [$cod]);
        if (!$existe) Responder::error(['Expediente no encontrado'], 404);
        Database::ejecutar('DELETE FROM expedientes WHERE codigo = ?', [$cod]);  /* CASCADE retira los detalles */
        Bitacora::registrar('Eliminar expediente', $cod);
        Responder::ok();
    }

    /* ================= helpers ================= */

    /** fila del detalle con su rol autorizado (para el gate de evaluación) */
    private static function detalleRequisito(string $cod, string $rq): ?array
    {
        return Database::fila(
            'SELECT d.requisito, d.estado, rc.rol_autorizado
               FROM expedientes_detalle d
               JOIN requisitos_catalogo rc ON rc.codigo = d.requisito
              WHERE d.expediente = ? AND d.requisito = ?',
            [$cod, $rq]
        );
    }

    /** cabecera de vw_expedientes → camelCase plano para la UI */
    private static function cabeceraJs(array $f): array
    {
        return [
            'codigo' => $f['codigo'],
            'estudiante' => $f['estudiante'],
            'dni' => $f['dni'],
            'nombre' => trim($f['apellidos'] . ', ' . $f['nombres']),
            'carrera' => $f['carrera'],
            'carreraNombre' => $f['carrera_nombre'],
            'estadoGeneral' => $f['estado_general'],
            'fechaApertura' => $f['fecha_apertura'],
            'totalRequisitos' => (int)$f['total_requisitos'],
            'validados' => (int)$f['validados'],
            'pendientes' => (int)$f['pendientes'],
        ];
    }

    /** respuesta estándar del expediente: cabecera + requisitos aplanados */
    private static function responderDetalle(string $cod): void
    {
        $cab = Database::fila('SELECT * FROM vw_expedientes WHERE codigo = ?', [$cod]);
        if (!$cab) Responder::error(['Expediente no encontrado'], 404);
        $dets = Database::filas(
            "SELECT d.requisito, rc.nombre_requisito, rc.categoria, rc.rol_autorizado,
                    d.estado, d.observacion, d.evaluado_por, uu.nombre AS evaluador, d.evaluado_en
               FROM expedientes_detalle d
               JOIN requisitos_catalogo rc ON rc.codigo = d.requisito
               LEFT JOIN usuarios uu ON uu.codigo = d.evaluado_por
              WHERE d.expediente = ?
              ORDER BY rc.categoria, d.requisito",
            [$cod]
        );
        Responder::ok([
            'registro' => self::cabeceraJs($cab),
            'requisitos' => array_map(function ($d) {
                return [
                    'requisito' => $d['requisito'],
                    'nombre' => $d['nombre_requisito'],
                    'categoria' => $d['categoria'],
                    'rolAutorizado' => $d['rol_autorizado'],
                    'estado' => $d['estado'],
                    'observacion' => $d['observacion'],
                    'evaluador' => $d['evaluador'],
                    'evaluadoEn' => $d['evaluado_en'],
                ];
            }, $dets),
        ]);
    }
}
