<?php
/* AuthHandler.php — POST /login, /logout · GET /me */

final class AuthHandler
{
    public static function login(): void
    {
        $cuerpo = Responder::cuerpo();
        $usuario = Validador::limpiar($cuerpo['usuario'] ?? '');
        $clave = (string)($cuerpo['clave'] ?? '');
        if ($usuario === '' || $clave === '') {
            Responder::error(['Usuario y clave son obligatorios']);
        }
        $res = Auth::entrar($usuario, $clave);
        if (!$res['ok']) Responder::error([$res['error']], 401);
        unset($res['ok']);
        Responder::ok($res);
    }

    public static function logout(): void
    {
        Auth::requiere();
        Auth::salir(Auth::token() ?? '');
        Responder::ok();
    }

    public static function me(): void
    {
        $u = Auth::requiere();
        $u['egresado'] = Auth::esEgresado($u);
        $est = Auth::estudianteDeUsuario($u);
        Responder::ok(['usuario' => $u, 'estudiante' => $est]);
    }
}
