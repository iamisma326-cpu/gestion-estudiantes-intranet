<?php
/* Responder.php — helpers de respuesta JSON con el MISMO contrato que Store:
   {"ok":true, "registro": {...}} | {"ok":false, "errores": ["..."]} */

final class Responder
{
    public static function ok(array $datos = [], int $status = 200): void
    {
        http_response_code($status);
        header('Content-Type: application/json; charset=utf-8');
        echo json_encode(array_merge(['ok' => true], $datos), JSON_UNESCAPED_UNICODE);
        exit;
    }

    /** lista de registros (Api.leer) */
    public static function lista(array $registros, int $status = 200): void
    {
        self::ok(['registros' => $registros], $status);
    }

    public static function error(array $errores, int $status = 400): void
    {
        http_response_code($status);
        header('Content-Type: application/json; charset=utf-8');
        echo json_encode(['ok' => false, 'errores' => $errores], JSON_UNESCAPED_UNICODE);
        exit;
    }

    public static function denegado(string $msg = 'No autorizado'): void
    {
        self::error([$msg], 401);
    }

    public static function prohibido(string $msg = 'Su rol no permite esta acción'): void
    {
        self::error([$msg], 403);
    }

    /** body JSON del request (POST/PUT) */
    public static function cuerpo(): array
    {
        $bruto = file_get_contents('php://input');
        if ($bruto === '' || $bruto === false) return [];
        $datos = json_decode($bruto, true);
        if (!is_array($datos)) return [];
        return $datos;
    }
}
