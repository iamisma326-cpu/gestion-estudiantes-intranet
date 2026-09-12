<?php
/* Auth.php — sesión por token + verificación de roles (espejo de js/negocio/autenticacion.js) */

final class Auth
{
    /** djb2 — puerto EXACTO de hashSimple() (esquema.js:364-368). JS usa >>>0 → máscara 2^32. */
    public static function hashSimple(string $txt): string
    {
        $h = 5381;
        $len = strlen($txt);
        for ($i = 0; $i < $len; $i++) {
            $h = (($h << 5) + $h + ord($txt[$i])) & 0xFFFFFFFF;
        }
        return 'h' . base_convert((string)$h, 10, 36);
    }

    /** Login: verifica clave (bcrypt o legacy djb2 con rehash) y crea sesión con token. */
    public static function entrar(string $usuario, string $clave): array
    {
        $u = Database::fila("SELECT * FROM usuarios WHERE usuario = ?", [$usuario]);
        if (!$u) return ['ok' => false, 'error' => 'Usuario o contraseña incorrectos'];
        if ($u['estado'] !== 'Activo') return ['ok' => false, 'error' => 'Usuario inactivo'];

        $hash = $u['clave_hash'];
        if (str_starts_with($hash, 'h')) {
            /* legacy hashSimple → verificar y REHASH a bcrypt en el mismo login */
            if (self::hashSimple($clave) !== $hash) {
                return ['ok' => false, 'error' => 'Usuario o contraseña incorrectos'];
            }
            Database::ejecutar("UPDATE usuarios SET clave_hash = ? WHERE codigo = ?",
                [password_hash($clave, PASSWORD_DEFAULT), $u['codigo']]);
        } elseif (!password_verify($clave, $hash)) {
            return ['ok' => false, 'error' => 'Usuario o contraseña incorrectos'];
        }

        $token = bin2hex(random_bytes(32));
        $cfg = require __DIR__ . '/../config/config.php';
        $horas = (int)($cfg['sesion']['horas'] ?? 8);
        Database::ejecutar(
            "INSERT INTO sesiones (token, usuario_cod, expira) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL ? HOUR))",
            [$token, $u['codigo'], $horas]
        );
        /* Fase B: purga de sesiones expiradas en cada login (índice idx_sesiones_expira) */
        Database::ejecutar("DELETE FROM sesiones WHERE expira < NOW()");
        Bitacora::registrar('Iniciar sesión', 'Rol: ' . $u['rol'], [
            'usuario' => $u['usuario'], 'rol' => $u['rol'],
        ]);
        return [
            'ok' => true,
            'usuario' => ['codigo' => $u['codigo'], 'usuario' => $u['usuario'], 'rol' => $u['rol'], 'nombre' => $u['nombre'],
                          'egresado' => self::esEgresado($u)],
            'token' => $token,
        ];
    }

    /** Egresado es un ESTADO (EXISTS en egresos por persona), no un rol:
        el alumno conserva su usuario Estudiante y su portal desbloquea "Mi Egreso". */
    public static function esEgresado(array $u): bool
    {
        return (bool)Database::escalar(
            "SELECT COUNT(*) FROM egresos eg
             JOIN estudiantes e ON e.codigo = eg.estudiante
             JOIN personas p ON p.id = e.persona_id
             WHERE p.id = (SELECT persona_id FROM usuarios WHERE codigo = ?)",
            [$u['codigo']]
        );
    }

    public static function salir(string $token): void
    {
        $ses = Database::fila("SELECT u.usuario, u.rol FROM sesiones s JOIN usuarios u ON u.codigo = s.usuario_cod WHERE s.token = ?", [$token]);
        if ($ses) {
            Database::ejecutar("DELETE FROM sesiones WHERE token = ?", [$token]);
            Bitacora::registrar('Cerrar sesión', '', ['usuario' => $ses['usuario'], 'rol' => $ses['rol']]);
        }
    }

    /** Usuario de la sesión actual (por header Authorization: Bearer) o null. */
    public static function usuarioActual(): ?array
    {
        $token = self::token();
        if (!$token) return null;
        $fila = Database::fila(
            "SELECT u.codigo, u.usuario, u.rol, u.nombre, u.estado
             FROM sesiones s JOIN usuarios u ON u.codigo = s.usuario_cod
             WHERE s.token = ? AND s.expira > NOW()",
            [$token]
        );
        if (!$fila || $fila['estado'] !== 'Activo') return null;
        return ['codigo' => $fila['codigo'], 'usuario' => $fila['usuario'], 'rol' => $fila['rol'], 'nombre' => $fila['nombre']];
    }

    public static function token(): ?string
    {
        $h = $_SERVER['HTTP_AUTHORIZATION'] ?? ($_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '');
        if (preg_match('/^Bearer\s+(\S+)$/i', $h, $m)) return $m[1];
        return null;
    }

    /** Exige sesión; devuelve el usuario o responde 401. */
    public static function requiere(): array
    {
        $u = self::usuarioActual();
        if (!$u) Responder::denegado('Sesión no válida o expirada');
        return $u;
    }

    /** Exige sesión con uno de los roles (403 si no). */
    public static function requiereRol(array $roles): array
    {
        $u = self::requiere();
        if (!in_array($u['rol'], $roles, true)) Responder::prohibido();
        return $u;
    }

    /** ¿El usuario actual tiene uno de estos roles? */
    public static function esRol(array $usuario, string ...$roles): bool
    {
        return in_array($usuario['rol'], $roles, true);
    }

    /* ===== espejo de los permisos de Sesion (autenticacion.js:38-44) ===== */
    public static function puedeEditarMatriculas(array $u): bool  { return self::esRol($u, 'Administrador', 'Secretaría'); }
    public static function puedeGestionarTramites(array $u): bool { return self::esRol($u, 'Administrador', 'Secretaría'); }
    public static function puedeRegistrarPagos(array $u): bool    { return self::esRol($u, 'Administrador', 'Secretaría', 'Tesorería'); }
    public static function puedeValidarVoucher(array $u): bool    { return self::esRol($u, 'Administrador', 'Tesorería'); }
    public static function puedeAprobarFoto(array $u): bool       { return self::esRol($u, 'Administrador', 'Secretaría'); }
    public static function puedeValidarCertificado(array $u): bool { return self::esRol($u, 'Administrador', 'Secretaría'); }
    public static function puedeGestionarSoporte(array $u): bool     { return self::esRol($u, 'Administrador', 'Soporte'); }
    public static function puedeResolverReserva(array $u): bool      { return self::esRol($u, 'Administrador', 'Soporte', 'Practicante'); }
    public static function puedeGestionarIncidencias(array $u): bool { return self::esRol($u, 'Administrador', 'Soporte', 'Practicante'); }
    public static function puedeAprobarProyecto(array $u): bool     { return self::esRol($u, 'Administrador', 'Secretaría'); }

    /** Estudiante (código E####) asociado al usuario de sesión — 3NF: por persona */
    public static function estudianteDeUsuario(array $u): ?string
    {
        /* 1) usuario → persona → estudiante (por DNI del username o persona_id) */
        $cod = Database::escalar(
            "SELECT e.codigo FROM usuarios u
             JOIN estudiantes e ON e.persona_id = u.persona_id
             WHERE u.codigo = ?", [$u['codigo']]
        );
        if ($cod) return $cod;
        /* 2) fallback: DNI del username contra el documento de la persona */
        $cod = Database::escalar(
            "SELECT e.codigo FROM estudiantes e
             JOIN personas p ON p.id = e.persona_id
             WHERE p.tipo_documento = 'DNI' AND p.numero_documento = ?",
            [$u['usuario']]
        );
        return $cod;
    }

    /** Docente (código D###) asociado al usuario de sesión (academico.js:28-31) */
    public static function docenteDeUsuario(array $u): ?string
    {
        return Database::escalar("SELECT codigo FROM docentes WHERE usuario_cod = ?", [$u['codigo']]);
    }
}
