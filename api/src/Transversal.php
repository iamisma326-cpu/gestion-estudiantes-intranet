<?php
/* Bitacora.php + Notificaciones.php — servicios transversales (espejo de Sesion.registrarAccion y Notificaciones.crear) */

final class Bitacora
{
    /** $who: ['usuario'=>string, 'rol'=>string] — si es null usa la sesión actual
        Fase A 3NF: escribe usuario_cod (FK usuarios) + usuario texto (forense) */
    public static function registrar(string $accion, string $detalle = '', ?array $who = null): void
    {
        $u = Auth::usuarioActual();
        if ($who === null) {
            $who = ['usuario' => $u['usuario'] ?? 'anónimo', 'rol' => $u['rol'] ?? '—'];
        }
        Database::ejecutar(
            "INSERT INTO bitacora (usuario, rol, accion, detalle, usuario_cod) VALUES (?, ?, ?, ?, ?)",
            [$who['usuario'], $who['rol'], $accion, $detalle, $u['codigo'] ?? null]
        );
    }
}

final class Notificaciones
{
    /** Crear notificación (email simulado, igual que notificaciones.js:5-15) */
    public static function crear(string $destinatario, string $tipo, string $mensaje): void
    {
        Database::ejecutar(
            "INSERT INTO notificaciones (destinatario, tipo, mensaje, leida, email_simulado) VALUES (?, ?, ?, 0, 1)",
            [$destinatario, $tipo, $mensaje]
        );
    }
}
