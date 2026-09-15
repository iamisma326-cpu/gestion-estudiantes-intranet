<?php
/* Tablas.php — mapa entidad JS ↔ tabla SQL y camelCase ↔ snake_case */

final class Tablas
{
    /** entidad JS (Store) → tabla MySQL */
    private static array $mapa = [
        'usuarios'             => 'usuarios',
        'carreras'            => 'carreras',
        'turnos'              => 'turnos',
        'ciclos'              => 'ciclos',
        'semestres'           => 'semestres',
        'conceptosPago'        => 'conceptos_pago',
        'tiposMatricula'       => 'tipos_matricula',
        'tiposTramite'         => 'tipos_tramite',
        'docentes'            => 'docentes',
        'unidadesDidacticas'  => 'unidades_didacticas',
        'estudiantes'         => 'estudiantes',
        'vacantes'            => 'vacantes',
        'matriculas'          => 'matriculas',
        'pagos'               => 'pagos',
        'tramites'            => 'tramites',
        'carnes'              => 'carnes',
        'horarios'            => 'horarios',
        'notas'               => 'notas',
        'asistencias'         => 'asistencias',
        'autoAsistenciaVentanas' => 'auto_asistencia_ventanas',
        'encuestas'           => 'encuestas',
        'encuestasRespuestas' => 'encuestas_respuestas',
        'evaluaciones'        => 'evaluaciones',
        'silabos'             => 'silabos',
        'cursosExternos'      => 'cursos_externos',
        'certificadosExternos'=> 'certificados_externos',
        'notificaciones'      => 'notificaciones',
        'bitacora'            => 'bitacora',
        'tiposEquipo'         => 'tipos_equipo',
        'laboratorios'        => 'laboratorios',
        'practicantes'        => 'practicantes',
        'equipos'             => 'equipos',
        'mantenimientos'      => 'mantenimientos',
        'reservasEquipos'     => 'reservas_equipos',
        'incidencias'         => 'incidencias',
        'proyectos'           => 'proyectos',
        'proyectosCategorias' => 'proyectos_categorias',
        'asistenciasPracticantes' => 'asistencias_practicantes',
        'justificaciones'      => 'justificaciones',
        'asistenciaEmergencia' => 'asistencia_emergencia',
        'prestamosEquipos'     => 'prestamos_equipos',
        'egresos'              => 'egresos',
        'seguimientoEgresados' => 'seguimiento_egresados',
        'avisos'               => 'avisos',
        'avisosDestinatarios'  => 'avisos_destinatarios',
        /* expedientes de egresados (2026-09-14) */
        'expedientes'          => 'expedientes',
        'expedientesDetalle'   => 'expedientes_detalle',
        'requisitosCatalogo'   => 'requisitos_catalogo',
        /* automatización WhatsApp (2026-09-12, análisis v5) */
        'whatsappPlantillas'   => 'whatsapp_plantillas',
        'whatsappRegistrados'  => 'whatsapp_registrados',
        'whatsappMensajes'     => 'whatsapp_mensajes',
        'whatsappDespachos'    => 'whatsapp_despachos',
    ];

    public static function tabla(string $entidad): string
    {
        return self::$mapa[$entidad] ?? $entidad;
    }

    public static function existe(string $entidad): bool
    {
        return isset(self::$mapa[$entidad]);
    }

    /** camelCase JS → snake_case SQL */
    public static function campo(string $campo): string
    {
        /* excepciones donde el nombre SQL difiere de la conversión automática */
        $excepciones = [
            'usuario' => 'usuario_cod',        // docentes.usuario → columna FK
            'claveHash' => 'clave_hash',
            'clave' => 'clave_hash',
        ];
        if (isset($excepciones[$campo])) return $excepciones[$campo];
        return strtolower(preg_replace('/([a-z0-9])([A-Z])/', '$1_$2', $campo));
    }

    /** snake_case SQL → camelCase JS (para respuestas) */
    public static function campoJs(string $col): string
    {
        $excepciones = [
            'usuario_cod' => 'usuario',
            'clave_hash'  => 'claveHash',
        ];
        if (isset($excepciones[$col])) return $excepciones[$col];
        $partes = explode('_', $col);
        $primera = array_shift($partes);
        return $primera . implode('', array_map('ucfirst', $partes));
    }

    /** campo id de una entidad JS */
    public static function defId(string $entidad): string
    {
        $ids = [
            'notificaciones' => 'id',
            'bitacora' => 'id',
            'whatsappRegistrados' => 'id',
            'whatsappMensajes' => 'id',
            'whatsappDespachos' => 'id',
        ];
        return $ids[$entidad] ?? 'codigo';
    }

    /** convierte una fila SQL (snake) a formato JS (camel) — para respuestas compatibles con la UI */
    public static function filaAJs(array $fila, string $entidad): array
    {
        $salida = [];
        foreach ($fila as $col => $valor) {
            if (in_array($col, ['estado_vigente'], true)) continue;   // columna técnica
            $v = $valor;
            /* horas TIME de MySQL "HH:MM:SS" → "HH:MM" (igual que la UI esperaba del localStorage) */
            if (is_string($v) && preg_match('/^\d{2}:\d{2}:\d{2}$/', $v)) {
                $v = substr($v, 0, 5);
            }
            $salida[Tablas::campoJs($col)] = $v;
        }
        return $salida;
    }

    /** lista de filas SQL → camelCase */
    public static function filasAJs(array $filas, string $entidad): array
    {
        return array_map(fn($f) => self::filaAJs($f, $entidad), $filas);
    }
}
