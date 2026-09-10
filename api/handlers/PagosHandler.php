<?php
/* PagosHandler.php — pagos + workflow voucher (pagos.js)
   GET    /pagos[?estudiante=&semestre=&tipo=&voucherEstado=]
   GET    /pagos/vouchers-pendientes
   GET    /pagos/pago-matricula/{estudiante}/{semestre}
   GET    /pagos/{cod}
   POST   /pagos                     → registrar (Sec/Tes/Admin)
   DELETE /pagos/{cod}               → eliminar (Sec/Tes/Admin)
   POST   /pagos/{cod}/voucher       → estudiante sube voucher (F3)
   POST   /pagos/{cod}/validar-voucher → Tesorería valida */

final class PagosHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $id = $resto[0] ?? null;
        $accion = $resto[1] ?? '';

        if ($metodo === 'GET' && $id === 'vouchers-pendientes') return self::vouchersPendientes();
        if ($metodo === 'GET' && $id === 'pago-matricula')      return self::pagoMatricula($resto[1] ?? '', $resto[2] ?? '');

        if ($metodo === 'POST' && $accion === 'voucher')          return self::subirVoucher((string)$id);
        if ($metodo === 'POST' && $accion === 'validar-voucher')  return self::validarVoucher((string)$id);
        if ($metodo === 'POST' && $id === 'subir-voucher')        return self::subirVoucherDirecto();
        if ($metodo === 'POST' && $id === 'voucher-estado')       return self::setVoucherEstado();

        if ($metodo === 'GET' && $id) return self::obtener((string)$id);
        if ($metodo === 'GET')        return self::listar();
        if ($metodo === 'POST')       return self::registrar();
        if ($metodo === 'DELETE' && $id) return self::eliminar((string)$id);
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- lecturas ---------- */

    /** código tipos_pago del nombre legible ('Matrícula' → TPM) */
    private static function tpCodigo(string $nombre): ?string
    {
        return Database::escalar('SELECT codigo FROM tipos_pago WHERE nombre = ?', [$nombre]);
    }

    /** SELECT pagos con tipo legible (contrato UI) */
    private static function sqlPagos(string $where = ''): string
    {
        return "SELECT p.*, tp.nombre AS tipo FROM pagos p JOIN tipos_pago tp ON tp.codigo = p.tipo_pago $where";
    }

    private static function listar(): void
    {
        Auth::requiere();
        $where = [];
        $params = [];
        foreach (['estudiante', 'semestre', 'voucherEstado'] as $f) {
            if (isset($_GET[$f]) && $_GET[$f] !== '') {
                $col = Tablas::campo($f);
                $where[] = "p.`$col` = ?";
                $params[] = $_GET[$f];
            }
        }
        if (isset($_GET['tipo']) && $_GET['tipo'] !== '') {
            $tp = self::tpCodigo((string)$_GET['tipo']);
            if (!$tp) { Responder::lista([]); return; }
            $where[] = 'p.tipo_pago = ?';
            $params[] = $tp;
        }
        /* estudiante: si rol Estudiante, forzar el suyo */
        $u = Auth::usuarioActual();
        if ($u && $u['rol'] === 'Estudiante') {
            $estCod = Auth::estudianteDeUsuario($u);
            if ($estCod) { $where[] = 'p.estudiante = ?'; $params[] = $estCod; }
        }
        $sql = self::sqlPagos($where ? 'WHERE ' . implode(' AND ', $where) : '') . ' ORDER BY p.codigo DESC';
        Responder::lista(Tablas::filasAJs(Database::filas($sql, $params), 'pagos'));
    }

    private static function obtener(string $cod): void
    {
        Auth::requiere();
        $p = Database::fila(self::sqlPagos('WHERE p.codigo = ?'), [$cod]);
        if (!$p) Responder::error(['Pago no encontrado'], 404);
        $reg = Tablas::filaAJs($p, 'pagos');
        $v = Database::fila(
            "SELECT id, mime, tamano FROM archivos WHERE entidad='pagos' AND registro=? AND tipo_documento='voucher' ORDER BY id DESC LIMIT 1",
            [$cod]
        );
        $reg['voucher'] = $v ? ['archivoId' => (int)$v['id'], 'mime' => $v['mime'], 'tamano' => (int)$v['tamano']] : null;
        Responder::ok(['registro' => $reg]);
    }

    private static function vouchersPendientes(): void
    {
        Auth::requiereRol(['Administrador', 'Tesorería', 'Secretaría']);
        Responder::lista(Tablas::filasAJs(
            Database::filas(self::sqlPagos("WHERE p.voucher_estado = 'Pendiente'") . ' ORDER BY p.codigo'),
            'pagos'
        ));
    }

    private static function pagoMatricula(string $est, string $sem): void
    {
        Auth::requiere();
        if ($sem === '') $sem = Semestre::activo() ?? '';
        $p = Database::fila(
            self::sqlPagos('WHERE p.estudiante=? AND p.semestre=? AND p.tipo_pago=?'),
            [$est, $sem, self::tpCodigo('Matrícula') ?? 'TPM']
        );
        Responder::ok(['registro' => $p ? Tablas::filaAJs($p, 'pagos') : null]);
    }

    /* ---------- escrituras ---------- */

    /** Pagos.registrar (pagos.js:16-24) — Sec/Tes/Admin */
    private static function registrar(): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeRegistrarPagos($u)) {
            Responder::error(['Su rol no permite registrar pagos'], 403);
        }
        $datos = Responder::cuerpo();
        $sem = $datos['semestre'] ?? (Semestre::activo() ?? '');
        $datos['semestre'] = $sem;
        $datos['tipo'] = $datos['tipo'] ?? 'Otro';
        $tp = self::tpCodigo((string)$datos['tipo']);
        if (!$tp) Responder::error(['Tipo de pago no válido']);

        $res = Validador::validar('pagos', $datos);
        if (!$res['ok']) Responder::error($res['errores']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('pagos');
            $pdo->prepare(
                'INSERT INTO pagos (codigo, estudiante, concepto, monto, fecha, semestre, tipo_pago, voucher_estado, intentos)
                 VALUES (?,?,?,?,?,?,?,?,0)'
            )->execute([
                $codigo, $datos['estudiante'], $datos['concepto'], (float)$datos['monto'],
                $datos['fecha'] ?? date('Y-m-d'), $sem, $tp, 'Sin voucher',
            ]);
            Bitacora::registrar('Registrar pago', $codigo . ' — estudiante ' . $datos['estudiante'] . ', S/ ' . $datos['monto']);
            $pdo->commit();
            $fila = Database::fila(self::sqlPagos('WHERE p.codigo = ?'), [$codigo]);
            Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], 'pagos')]);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    private static function eliminar(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeRegistrarPagos($u)) {
            Responder::error(['Su rol no permite eliminar pagos'], 403);
        }
        $n = Database::ejecutar('DELETE FROM pagos WHERE codigo = ?', [$cod]);
        if ($n === 0) Responder::error(['Pago no encontrado'], 404);
        Bitacora::registrar('Eliminar pago', $cod);
        Responder::ok();
    }

    /** Pagos.subirVoucher (pagos.js:50-83) — sobre pago existente {cod} */
    private static function subirVoucher(string $cod): void
    {
        $u = Auth::requiere();
        $cuerpo = Responder::cuerpo();
        $dataURL = (string)($cuerpo['dataURL'] ?? '');
        $p = Database::fila('SELECT * FROM pagos WHERE codigo = ?', [$cod]);
        if (!$p) Responder::error(['Pago no encontrado'], 404);
        $esDueño = Auth::estudianteDeUsuario($u) === $p['estudiante'];
        if (!$esDueño && !Auth::esRol($u, 'Administrador', 'Secretaría', 'Tesorería')) {
            Responder::prohibido();
        }
        self::guardarVoucher($p, $dataURL, $u);
        Responder::ok();
    }

    /** sube voucher sin pago previo: crea el pago de matrícula (CP01) — como el botón del portal estudiante */
    private static function subirVoucherDirecto(): void
    {
        $u = Auth::requiere();
        $cuerpo = Responder::cuerpo();
        $dataURL = (string)($cuerpo['dataURL'] ?? '');
        $codEst = $cuerpo['estudiante'] ?? Auth::estudianteDeUsuario($u);
        if (!$codEst) Responder::error(['No se pudo determinar el estudiante']);
        if ($u['rol'] === 'Estudiante' && Auth::estudianteDeUsuario($u) !== $codEst) {
            Responder::prohibido();
        }
        $semCod = Semestre::activo();
        if (!$semCod) Responder::error(['No hay semestre activo']);

        $p = Database::fila(
            "SELECT * FROM pagos WHERE estudiante=? AND semestre=? AND tipo_pago='TPM' LIMIT 1",
            [$codEst, $semCod]
        );
        if (!$p) {
            /* crea el pago de matrícula con el monto de CP01 */
            $concepto = Database::fila("SELECT * FROM conceptos_pago WHERE codigo='CP01'");
            $pdo = Database::pdo();
            $pdo->beginTransaction();
            try {
                $codigo = Codigos::siguiente('pagos');
                $pdo->prepare(
                    "INSERT INTO pagos (codigo, estudiante, concepto, monto, fecha, semestre, tipo_pago, voucher_estado, intentos)
                     VALUES (?,?,?,?,?,?, 'TPM', 'Sin voucher', 0)"
                )->execute([$codigo, $codEst, 'CP01', (float)($concepto['monto'] ?? 0), date('Y-m-d'), $semCod]);
                $p = Database::fila('SELECT * FROM pagos WHERE codigo = ?', [$codigo]);
                $pdo->commit();
            } catch (Throwable $e) {
                if ($pdo->inTransaction()) $pdo->rollBack();
                throw $e;
            }
        }
        self::guardarVoucher($p, $dataURL, $u);
        Responder::ok(['registro' => ['codigo' => $p['codigo']]]);
    }

    /** núcleo compartido del guardado de voucher (pagos.js:53-81) */
    private static function guardarVoucher(array $p, string $dataURL, array $u): void
    {
        if (!preg_match('#^data:(image/(png|jpe?g)|application/pdf)#', $dataURL)) {
            Responder::error(['El voucher debe ser imagen (PNG/JPG) o PDF']);
        }
        $bin = EstudiantesHandler::decodificarDataUrl($dataURL, $mime);
        if ($bin === null) Responder::error(['Voucher inválido']);
        if (strlen($bin) > 2500000) {
            Responder::error(['El voucher excede 2 MB (comprimido). Use una imagen más liviana.']);
        }
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $pdo->prepare("DELETE FROM archivos WHERE entidad='pagos' AND registro=? AND tipo_documento='voucher'")->execute([$p['codigo']]);
            $pdo->prepare("INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_por) VALUES ('pagos', ?, 'voucher', ?, ?, ?, ?)")
                ->execute([$p['codigo'], $mime, strlen($bin), $bin, $u['usuario']]);
            $pdo->prepare("UPDATE pagos SET voucher_estado='Pendiente', motivo_rechazo='', intentos = intentos + 1 WHERE codigo=?")
                ->execute([$p['codigo']]);
            Bitacora::registrar('Subir voucher', $p['codigo'] . ' — ' . $p['estudiante']);
            /* avanza la etapa del trámite y notifica (pagos.js:75-80) */
            $m = MatriculasHandler::enTramiteDe($p['estudiante'], $p['semestre']);
            if ($m) {
                $pdo->prepare("UPDATE matriculas SET etapa='En validación' WHERE codigo=?")->execute([$m['codigo']]);
                Notificaciones::crear($p['estudiante'], 'Voucher recibido',
                    'Su voucher de matrícula fue recibido y está pendiente de validación por Tesorería (' . $p['codigo'] . ').');
            }
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    /** Pagos.validarVoucher (pagos.js:86-111) — Tesorería */
    private static function validarVoucher(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeValidarVoucher($u)) {
            Responder::error(['Su rol no permite validar vouchers (solo Tesorería)'], 403);
        }
        $cuerpo = Responder::cuerpo();
        $aprobar = !empty($cuerpo['aprobar']);
        $motivo = Validador::limpiar($cuerpo['motivo'] ?? '');

        $p = Database::fila('SELECT * FROM pagos WHERE codigo = ?', [$cod]);
        if (!$p) Responder::error(['Pago no encontrado'], 404);
        if ($p['voucher_estado'] !== 'Pendiente') {
            Responder::error(['El voucher ya fue validado (' . $p['voucher_estado'] . ')']);
        }
        if (!$aprobar && $motivo === '') {
            Responder::error(['Indique el motivo del rechazo']);
        }

        $nuevoEstado = $aprobar ? 'Aprobado' : 'Rechazado';
        Database::ejecutar(
            'UPDATE pagos SET voucher_estado=?, motivo_rechazo=?, fecha_validacion=?, validado_por=? WHERE codigo=?',
            [$nuevoEstado, $aprobar ? null : $motivo, date('Y-m-d'), $u['usuario'], $cod]
        );
        Bitacora::registrar($aprobar ? 'Aprobar voucher' : 'Rechazar voucher',
            $cod . ' — ' . $p['estudiante'] . ($aprobar ? '' : ' (' . $motivo . ')'));
        /* sincroniza la matrícula en trámite (pagos.js:102-103) */
        $m = MatriculasHandler::enTramiteDe($p['estudiante'], $p['semestre']);
        if ($m) {
            Database::ejecutar('UPDATE matriculas SET voucher_ok = ? WHERE codigo = ?', [(int)$aprobar, $m['codigo']]);
        }
        Notificaciones::crear($p['estudiante'], $aprobar ? 'Voucher aprobado' : 'Voucher rechazado',
            $aprobar
                ? 'Su voucher de matrícula (' . $cod . ') fue aprobado por Tesorería.'
                : 'Su voucher de matrícula (' . $cod . ') fue rechazado. Motivo: ' . $motivo . '. Puede volver a subirlo.');
        Responder::ok();
    }

    /** setVoucherEstado — usado por la bandeja de pagos UI (pago directo con voucher) */
    private static function setVoucherEstado(): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeRegistrarPagos($u)) Responder::prohibido();
        $cuerpo = Responder::cuerpo();
        $cod = (string)($cuerpo['codigo'] ?? '');
        $estado = (string)($cuerpo['voucherEstado'] ?? '');
        if (!in_array($estado, ['Sin voucher', 'Pendiente', 'Aprobado', 'Rechazado'], true)) {
            Responder::error(['Estado de voucher inválido']);
        }
        $p = Database::fila('SELECT * FROM pagos WHERE codigo = ?', [$cod]);
        if (!$p) Responder::error(['Pago no encontrado'], 404);
        Database::ejecutar(
            'UPDATE pagos SET voucher_estado=?, fecha_validacion=?, validado_por=? WHERE codigo=?',
            [$estado, date('Y-m-d'), $u['usuario'], $cod]
        );
        Bitacora::registrar('Actualizar voucher', $cod . ' → ' . $estado);
        $m = MatriculasHandler::enTramiteDe($p['estudiante'], $p['semestre']);
        if ($m) {
            Database::ejecutar('UPDATE matriculas SET voucher_ok = ? WHERE codigo = ?',
                [(int)($estado === 'Aprobado'), $m['codigo']]);
        }
        Responder::ok();
    }
}
