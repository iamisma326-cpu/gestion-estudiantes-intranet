<?php
/* config.php — credenciales del backend (NO subir a git)
   Dev local por defecto. Producción (InfinityFree): renombrar config.produccion.php
   → config.php al subir por FTP. */

date_default_timezone_set('America/Lima');

return [
    'db' => [
        'host'    => 'localhost',
        'name'    => 'gestion_estudiantes',
        'user'    => 'gestion_app',
        'pass'    => 'GEST2026app',
        'charset' => 'utf8mb4',
    ],
    'sesion' => [
        'horas'  => 8,          // expiración del token
    ],
    'limites' => [
        'voucher_max_bytes' => 2500000,  // 2.5MB (pagos.js:55)
        'foto_max_bytes'    => 1200000,  // 1.2MB  (estudiantes.js:14)
        'foto_reintentos'   => 3,        // (estudiantes.js:16)
    ],
    'roles' => [
        'Administrador', 'Secretaría', 'Tesorería', 'Estudiante', 'Docente', 'Soporte', 'Practicante',
    ],
    /* matriz de permisos — ESPEJO EXACTO de js/negocio/autenticacion.js:38-44 */
    'permisos' => [
        'puedeEditarMatriculas'  => ['Administrador', 'Secretaría'],
        'puedeGestionarTramites' => ['Administrador', 'Secretaría'],
        'puedeRegistrarPagos'    => ['Administrador', 'Secretaría', 'Tesorería'],
        'puedeValidarVoucher'    => ['Administrador', 'Tesorería'],
        'puedeAprobarFoto'       => ['Administrador', 'Secretaría'],
        'puedeValidarCertificado'=> ['Administrador', 'Secretaría'],
        'puedeGestionarSoporte'    => ['Administrador', 'Soporte'],
        'puedeResolverReserva'     => ['Administrador', 'Soporte', 'Practicante'],
        'puedeGestionarIncidencias'=> ['Administrador', 'Soporte', 'Practicante'],
        'puedeAprobarProyecto'     => ['Administrador', 'Secretaría'],
    ],
];
