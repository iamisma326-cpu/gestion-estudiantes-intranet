<?php
/* Bitacora.php + Notificaciones.php — servicios transversales (espejo de Sesion.registrarAccion y Notificaciones.crear) */

final class Bitacora
{
    /** $who: ['usuario'=>string, 'rol'=>string] — si es null usa la sesión actual */
    public static function registrar(string $accion, string $detalle = '', ?array $who = null): void
    {
        if ($who === null) {
            $u = Auth::usuarioActual();
            $who = ['usuario' => $u['usuario'] ?? 'anónimo', 'rol' => $u['rol'] ?? '—'];
        }
        Database::ejecutar(
            "INSERT INTO bitacora (usuario, rol, accion, detalle) VALUES (?, ?, ?, ?)",
            [$who['usuario'], $who['rol'], $accion, $detalle]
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
