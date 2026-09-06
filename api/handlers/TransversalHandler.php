<?php
/* TransversalHandler.php — archivos, notificaciones, bitácora, semestre activo */

final class Semestre
{
    /** código del semestre activo o null (Pagos.semestreActivo) */
    public static function activo(): ?string
    {
        return Database::escalar("SELECT codigo FROM semestres WHERE activo = 1 LIMIT 1");
    }

    public static function filaActivo(): ?array
    {
        return Database::fila("SELECT * FROM semestres WHERE activo = 1 LIMIT 1");
    }
}

final class TransversalHandler
{
    /* GET /archivos/{id}          → blob con Content-Type
       GET /archivos/{id}/dataurl  → {ok, dataUrl}  */
    public static function archivos(string $metodo, array $resto): void
    {
        Auth::requiere();
        $id = (int)($resto[0] ?? 0);
        if ($id <= 0) Responder::error(['Archivo no especificado'], 404);
        $modo = $resto[1] ?? '';
        $f = Database::fila('SELECT * FROM archivos WHERE id = ?', [$id]);
        if (!$f) Responder::error(['Archivo no encontrado'], 404);
        if ($modo === 'dataurl') {
            Responder::ok(['dataUrl' => 'data:' . $f['mime'] . ';base64,' . base64_encode($f['datos'])]);
        }
        header('Content-Type: ' . $f['mime']);
        header('Content-Disposition: inline; filename="' . ($f['entidad'] . '-' . $f['id']) . '"');
        echo $f['datos'];
        exit;
    }

    /* GET  /notificaciones            → de la sesión (estudiante o usuario)
       POST /notificaciones/{id}/leer  → marcar leída */
    public static function notificaciones(string $metodo, array $resto): void
    {
        $u = Auth::requiere();
        if ($metodo === 'POST' && ($resto[1] ?? '') === 'leer') {
            Database::ejecutar('UPDATE notificaciones SET leida = 1 WHERE id = ?', [(int)$resto[0]]);
            Responder::ok();
        }
        /* destinatario: código estudiante o username (igual que notificaciones.js) */
        $estCod = Auth::estudianteDeUsuario($u);
        $dests = [$u['usuario']];
        if ($estCod) $dests[] = $estCod;
        $marcas = implode(',', array_fill(0, count($dests), '?'));
        $filas = Database::filas(
            "SELECT id, destinatario, tipo, mensaje, leida, emailSimulado_ok FROM (SELECT id, destinatario, tipo, mensaje, leida, email_simulado AS emailSimulado_ok, fecha FROM notificaciones WHERE destinatario IN ($marcas) ORDER BY id DESC LIMIT 200) t ORDER BY id DESC",
            $dests
        );
        /* simplificar: re-leer sin alias para evitar confusión */
        $filas = Database::filas(
            "SELECT id, destinatario, tipo, mensaje, leida, email_simulado, fecha FROM notificaciones WHERE destinatario IN ($marcas) ORDER BY id DESC LIMIT 200",
            $dests
        );
        $salida = array_map(function ($f) {
            return [
                'id' => (int)$f['id'], 'destinatario' => $f['destinatario'], 'tipo' => $f['tipo'],
                'mensaje' => $f['mensaje'], 'leida' => (bool)$f['leida'],
                'emailSimulado' => (bool)$f['email_simulado'], 'fecha' => $f['fecha'],
            ];
        }, $filas);
        Responder::lista($salida);
    }

    /* GET /bitacora (Admin/Secretaría) */
    public static function bitacora(string $metodo, array $resto): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $filas = Database::filas('SELECT id, fecha, usuario, rol, accion, detalle FROM bitacora ORDER BY id DESC LIMIT 500');
        Responder::lista(array_map(fn($f) => [
            'id' => (int)$f['id'], 'fecha' => $f['fecha'], 'usuario' => $f['usuario'],
            'rol' => $f['rol'], 'accion' => $f['accion'], 'detalle' => $f['detalle'],
        ], $filas));
    }

    /* GET /semestre-activo → {ok, semestre} */
    public static function semestreActivo(string $metodo): void
    {
        Auth::requiere();
        $sem = Semestre::filaActivo();
        Responder::ok(['semestre' => $sem ? Tablas::filaAJs($sem, 'semestres') : null]);
    }
}
