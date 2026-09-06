<?php
/* router.php — router del PHP built-in server:
   - /api/*  → api/index.php (API JSON)
   - estáticos del proyecto (/, /js/*, /css/*, /index.html) se sirven directos */

$uri = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);

if (preg_match('#^/api(/.*)?$#', $uri)) {
    $_SERVER['PATH_INFO'] = $uri;
    require __DIR__ . '/../api/index.php';
    return true;
}

/* estático: resolver contra la raíz del proyecto */
$archivo = __DIR__ . '/..' . $uri;
if ($uri === '/' || !is_file($archivo)) {
    /* cualquier ruta no-archivo → SPA index.html (router por hash, no hace falta, pero seguro) */
    require __DIR__ . '/../index.html';
    return true;
}
return false;   // que el server sirva el estático
