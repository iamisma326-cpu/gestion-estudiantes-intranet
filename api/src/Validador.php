<?php
/* Validador.php — puerto del ESQUEMA JS (js/datos/esquema.js) a PHP.
   Devuelve {ok, errores[]} con los mismos mensajes que Store.validar. */

final class Validador
{
    /** Definiciones espejo del ESQUEMA JS: campos con n(req,tipo,min,max,patron,opciones,pk,et). */
    private static function definiciones(): array
    {
        $fecha = '/^\d{4}-\d{2}-\d{2}$/';
        $dni   = '/^\d{8}$/';
        $hora  = '/^\d{2}:\d{2}$/';
        $email = '/^[^\s@]+@[^\s@]+\.[^\s@]+$/';

        return [
            'usuarios' => ['id' => 'codigo', 'campos' => [
                ['n' => 'usuario',  'req' => true, 'et' => 'Usuario', 'unico' => true],
                ['n' => 'clave',   'req' => true, 'et' => 'Clave', 'soloInsert' => true],
                ['n' => 'rol',     'req' => true, 'et' => 'Rol', 'opciones' => ['Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante']], /* 'Egresado' es estado, no rol */
                ['n' => 'nombre',  'req' => true, 'et' => 'Nombre'],
                ['n' => 'estado',  'req' => true, 'et' => 'Estado', 'opciones' => ['Activo','Inactivo']],
            ]],
            'carreras' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código', 'mayus' => true],
                ['n' => 'nombre', 'req' => true, 'et' => 'Carrera'],
                ['n' => 'descripcion', 'et' => 'Descripción'],
            ]],
            'turnos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código', 'mayus' => true],
                ['n' => 'nombre', 'req' => true, 'et' => 'Turno'],
                ['n' => 'horario', 'req' => true, 'et' => 'Horario'],
            ]],
            'ciclos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código'],
                ['n' => 'nombre', 'req' => true, 'et' => 'Semestre'],
            ]],
            'semestres' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código'],
                ['n' => 'nombre', 'req' => true, 'et' => 'Ciclo'],
                ['n' => 'fechaInicio', 'req' => true, 'tipo' => 'date', 'et' => 'Inicio'],
                ['n' => 'fechaFin',    'req' => true, 'tipo' => 'date', 'et' => 'Fin'],
                ['n' => 'activo', 'req' => true, 'tipo' => 'bool', 'et' => 'Activo'],
            ]],
            'conceptosPago' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código'],
                ['n' => 'nombre', 'req' => true, 'et' => 'Concepto'],
                ['n' => 'monto', 'req' => true, 'tipo' => 'number', 'min' => 0, 'et' => 'Monto'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo', 'opciones' => ['Matrícula','Mensual','Trámite','Otro']],
            ]],
            'tiposMatricula' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código'],
                ['n' => 'nombre', 'req' => true, 'et' => 'Tipo'],
                ['n' => 'recargo', 'req' => true, 'tipo' => 'number', 'min' => 0, 'et' => 'Recargo %'],
            ]],
            'tiposTramite' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Procedimiento'],
                ['n' => 'codigo_tupa', 'et' => 'Cód. TUPA'],
                ['n' => 'categoria', 'req' => true, 'et' => 'Categoría'],
                ['n' => 'plazo_dias', 'tipo' => 'number', 'min' => 0, 'et' => 'Plazo (días hábiles)'],
                ['n' => 'concepto_pago', 'ref' => 'conceptosPago', 'et' => 'Derecho de pago'],
            ]],
            'docentes' => ['id' => 'codigo', 'campos' => [
                ['n' => 'usuario', 'et' => 'Usuario', 'ref' => 'usuarios'],
                ['n' => 'nombre', 'req' => true, 'et' => 'Nombres'],
                ['n' => 'apellido', 'req' => true, 'et' => 'Apellidos'],
                ['n' => 'email', 'tipo' => 'email', 'et' => 'Email'],
                ['n' => 'telefono', 'et' => 'Teléfono'],
                ['n' => 'especialidad', 'et' => 'Especialidad'],
            ]],
            'unidadesDidacticas' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código', 'mayus' => true],
                ['n' => 'nombre', 'req' => true, 'et' => 'Unidad didáctica'],
                ['n' => 'carrera', 'req' => true, 'ref' => 'carreras', 'et' => 'Carrera'],
                ['n' => 'ciclo', 'req' => true, 'ref' => 'ciclos', 'et' => 'Ciclo'],
                ['n' => 'creditos', 'req' => true, 'tipo' => 'number', 'min' => 0, 'et' => 'Créditos'],
                ['n' => 'estado', 'req' => true, 'et' => 'Estado', 'opciones' => ['Activo','Inactivo']],
            ]],
            'estudiantes' => ['id' => 'codigo', 'campos' => [
                ['n' => 'apellidos', 'req' => true, 'et' => 'Apellidos'],   /* → personas */
                ['n' => 'nombres', 'req' => true, 'et' => 'Nombres'],       /* → personas */
                ['n' => 'dni', 'req' => true, 'patron' => $dni, 'et' => 'DNI', 'unicoPersona' => true], /* → personas */
                ['n' => 'fechaNac', 'req' => true, 'tipo' => 'date', 'et' => 'Fecha de nacimiento'],   /* → personas */
                ['n' => 'sexo', 'req' => true, 'et' => 'Sexo', 'opciones' => ['M','F']],                /* → personas */
                ['n' => 'direccion', 'req' => true, 'et' => 'Dirección'],   /* → personas */
                ['n' => 'distrito', 'req' => true, 'et' => 'Distrito'],     /* → personas */
                ['n' => 'telefono', 'et' => 'Teléfono'],                    /* → personas */
                ['n' => 'correo', 'tipo' => 'email', 'et' => 'Correo'],      /* → personas */
                ['n' => 'estadoCivil', 'et' => 'Estado civil', 'opciones' => ['Soltero(a)','Casado(a)','Otro']],
                ['n' => 'ocupacion', 'et' => 'Ocupación'],
            ]],
            'matriculas' => ['id' => 'codigo', 'campos' => [
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'estudiante', 'req' => true, 'ref' => 'estudiantes', 'et' => 'Estudiante'],
                ['n' => 'carrera', 'req' => true, 'ref' => 'carreras', 'et' => 'Carrera'],
                ['n' => 'ciclo', 'req' => true, 'ref' => 'ciclos', 'et' => 'Ciclo'],
                ['n' => 'turno', 'req' => true, 'ref' => 'turnos', 'et' => 'Turno'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo', 'ref' => 'tiposMatricula'],
                ['n' => 'condicion', 'req' => true, 'et' => 'Condición', 'opciones' => ['Ingresante','Promovido','Promovido con curso a cargo','Repitente','Reingresante','Traslado']],
                ['n' => 'estado', 'req' => true, 'et' => 'Estado', 'opciones' => ['En trámite','Matriculado','Reservada','Anulada']],
                ['n' => 'etapa', 'et' => 'Etapa documental', 'opciones' => ['Documentos pendientes','En validación','Matriculado']],
                ['n' => 'voucherOk', 'tipo' => 'bool', 'et' => 'Voucher aprobado'],
                ['n' => 'fotoOk', 'tipo' => 'bool', 'et' => 'Foto aprobada'],
                ['n' => 'observacionesCursos', 'et' => 'Observaciones de cursos (según MINEDU)'],
                ['n' => 'turnoOrigen', 'et' => 'Turno de origen'],
            ]],
            'pagos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'estudiante', 'req' => true, 'ref' => 'estudiantes', 'et' => 'Estudiante'],
                ['n' => 'concepto', 'req' => true, 'ref' => 'conceptosPago', 'et' => 'Concepto'],
                ['n' => 'monto', 'req' => true, 'tipo' => 'number', 'min' => 0.01, 'et' => 'Monto'],
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo', 'opciones' => ['Matrícula','Mensual','Trámite','Otro']],
            ]],
            'tramites' => ['id' => 'codigo', 'campos' => [
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo', 'opciones' => ['Carné de Medio Pasaje','Cambio de Turno','Constancia de Matrícula','Duplicado de Carné']],
                ['n' => 'estudiante', 'req' => true, 'ref' => 'estudiantes', 'et' => 'Estudiante'],
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'estado', 'req' => true, 'et' => 'Estado', 'opciones' => ['Pendiente','En proceso','Aprobado','Rechazado','Listo para recojo']],
            ]],
            'horarios' => ['id' => 'codigo', 'campos' => [
                ['n' => 'unidad', 'req' => true, 'ref' => 'unidadesDidacticas', 'et' => 'Unidad didáctica'],
                ['n' => 'carrera', 'req' => true, 'ref' => 'carreras', 'et' => 'Carrera'],
                ['n' => 'ciclo', 'req' => true, 'ref' => 'ciclos', 'et' => 'Ciclo'],
                ['n' => 'turno', 'req' => true, 'ref' => 'turnos', 'et' => 'Turno'],
                ['n' => 'seccion', 'req' => true, 'et' => 'Sección'],
                ['n' => 'dia', 'req' => true, 'et' => 'Día', 'opciones' => ['LU','MA','MI','JU','VI','SA']],
                ['n' => 'horaInicio', 'req' => true, 'et' => 'Inicio'],
                ['n' => 'horaFin', 'req' => true, 'et' => 'Fin'],
                ['n' => 'aula', 'et' => 'Aula'],
                ['n' => 'docente', 'ref' => 'docentes', 'et' => 'Docente'],
                ['n' => 'cupoTotal', 'req' => true, 'tipo' => 'number', 'min' => 1, 'et' => 'Cupo total'],
            ]],
            'notas' => ['id' => 'codigo', 'campos' => [
                ['n' => 'estudiante', 'req' => true, 'ref' => 'estudiantes', 'et' => 'Estudiante'],
                ['n' => 'unidad', 'req' => true, 'ref' => 'unidadesDidacticas', 'et' => 'Unidad didáctica'],
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'nota', 'tipo' => 'number', 'min' => 0, 'max' => 20, 'et' => 'Nota (0-20)'],
                ['n' => 'estado', 'req' => true, 'et' => 'Estado', 'opciones' => ['Pendiente','Aprobado','Desaprobado']],
                ['n' => 'veces', 'req' => true, 'tipo' => 'number', 'min' => 1, 'et' => 'Veces llevado'],
            ]],
            'evaluaciones' => ['id' => 'codigo', 'campos' => [
                ['n' => 'unidad', 'req' => true, 'ref' => 'unidadesDidacticas', 'et' => 'Unidad didáctica'],
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo de evaluación', 'opciones' => ['Parcial 1','Parcial 2','Examen Final','Proyecto Final']],
                ['n' => 'fecha', 'req' => true, 'tipo' => 'date', 'et' => 'Fecha'],
                ['n' => 'horaInicio', 'et' => 'Hora inicio'],
                ['n' => 'horaFin', 'et' => 'Hora fin'],
                ['n' => 'peso', 'tipo' => 'number', 'min' => 0, 'max' => 100, 'et' => 'Peso (%)'],
                ['n' => 'observaciones', 'et' => 'Observaciones'],
            ]],
            'encuestas' => ['id' => 'codigo', 'campos' => [
                ['n' => 'titulo', 'req' => true, 'et' => 'Título'],
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'curso', 'req' => true, 'ref' => 'unidadesDidacticas', 'et' => 'Curso'],
                ['n' => 'docente', 'req' => true, 'ref' => 'docentes', 'et' => 'Docente'],
                ['n' => 'preguntas', 'req' => true, 'tipo' => 'array', 'et' => 'Preguntas'],
                ['n' => 'activa', 'req' => true, 'tipo' => 'bool', 'et' => 'Activa'],
            ]],
            'vacantes' => ['id' => 'codigo', 'campos' => [
                ['n' => 'semestre', 'req' => true, 'ref' => 'semestres', 'et' => 'Semestre'],
                ['n' => 'carrera', 'req' => true, 'ref' => 'carreras', 'et' => 'Carrera'],
                ['n' => 'turno', 'req' => true, 'ref' => 'turnos', 'et' => 'Turno'],
                ['n' => 'total', 'req' => true, 'tipo' => 'number', 'min' => 0, 'et' => 'Vacantes totales'],
            ]],
            'cursosExternos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'nombre', 'req' => true, 'et' => 'Curso'],
                ['n' => 'entidad', 'req' => true, 'et' => 'Entidad'],
                ['n' => 'url', 'req' => true, 'et' => 'Enlace', 'patron' => '/^https?:\\/\\//'],
                ['n' => 'categoria', 'req' => true, 'et' => 'Categoría', 'opciones' => ['Tecnología','Ofimática','Idiomas','Soft skills','Emprendimiento','Otro']],
                ['n' => 'duracion', 'et' => 'Duración'],
                ['n' => 'certificado', 'req' => true, 'tipo' => 'bool', 'et' => 'Emite certificado'],
                ['n' => 'activo', 'req' => true, 'tipo' => 'bool', 'et' => 'Activo'],
            ]],
            /* ===== módulo soporte (2026-09-10) ===== */
            'tiposEquipo' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código', 'mayus' => true],
                ['n' => 'nombre', 'req' => true, 'et' => 'Tipo de equipo'],
            ]],
            'laboratorios' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código', 'mayus' => true],
                ['n' => 'nombre', 'req' => true, 'et' => 'Laboratorio'],
                ['n' => 'ubicacion', 'et' => 'Ubicación'],
                ['n' => 'responsable', 'et' => 'Responsable', 'ref' => 'usuarios'],
                ['n' => 'activo', 'req' => true, 'tipo' => 'bool', 'et' => 'Activo'],
            ]],
            'practicantes' => ['id' => 'codigo', 'campos' => [
                ['n' => 'apellidos', 'req' => true, 'et' => 'Apellidos'],        /* → personas */
                ['n' => 'nombres', 'req' => true, 'et' => 'Nombres'],            /* → personas */
                ['n' => 'dni', 'req' => true, 'patron' => '/^\\d{8}$/', 'et' => 'DNI'],  /* → personas */
                ['n' => 'correo', 'tipo' => 'email', 'et' => 'Correo'],           /* → personas */
                ['n' => 'telefono', 'et' => 'Teléfono'],                          /* → personas */
                ['n' => 'area', 'req' => true, 'et' => 'Área'],
                ['n' => 'horarioEntrada', 'req' => true, 'et' => 'Hora entrada'],
                ['n' => 'horarioSalida', 'req' => true, 'et' => 'Hora salida'],
                ['n' => 'estado', 'req' => true, 'et' => 'Estado', 'opciones' => ['Activo','Finalizado','Retirado']],
                ['n' => 'supervisor', 'et' => 'Supervisor', 'ref' => 'usuarios'],
            ]],
            'equipos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'et' => 'Código'],
                ['n' => 'tipoEquipo', 'req' => true, 'ref' => 'tiposEquipo', 'et' => 'Tipo'],
                ['n' => 'laboratorio', 'et' => 'Laboratorio', 'ref' => 'laboratorios'],
                ['n' => 'nombre', 'req' => true, 'et' => 'Nombre del equipo'],
                ['n' => 'marca', 'et' => 'Marca'],
                ['n' => 'modelo', 'et' => 'Modelo'],
                ['n' => 'serie', 'et' => 'Serie'],
                ['n' => 'esPrestable', 'req' => true, 'tipo' => 'bool', 'et' => 'Prestable'],
                ['n' => 'estado', 'req' => true, 'et' => 'Estado', 'opciones' => ['Operativo','Mantenimiento','Dañado','Baja']],
            ]],
            'mantenimientos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'equipo', 'req' => true, 'ref' => 'equipos', 'et' => 'Equipo'],
                ['n' => 'fecha', 'req' => true, 'tipo' => 'date', 'et' => 'Fecha'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo', 'opciones' => ['Preventivo','Correctivo']],
                ['n' => 'descripcion', 'req' => true, 'et' => 'Descripción'],
                ['n' => 'costo', 'tipo' => 'number', 'min' => 0, 'et' => 'Costo (S/)'],
            ]],
            'reservasEquipos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'equipo', 'req' => true, 'ref' => 'equipos', 'et' => 'Equipo'],
                ['n' => 'fecha', 'req' => true, 'tipo' => 'date', 'et' => 'Fecha'],
                ['n' => 'horaInicio', 'req' => true, 'et' => 'Hora inicio'],
                ['n' => 'horaFin', 'req' => true, 'et' => 'Hora fin'],
                ['n' => 'motivo', 'et' => 'Motivo'],
            ]],
            'incidencias' => ['id' => 'codigo', 'campos' => [
                ['n' => 'equipo', 'et' => 'Equipo', 'ref' => 'equipos'],
                ['n' => 'laboratorio', 'et' => 'Laboratorio', 'ref' => 'laboratorios'],
                ['n' => 'tipo', 'req' => true, 'et' => 'Tipo', 'opciones' => ['Hardware','Software','Red','Otro']],
                ['n' => 'gravedad', 'req' => true, 'et' => 'Gravedad', 'opciones' => ['Baja','Media','Alta']],
                ['n' => 'descripcion', 'req' => true, 'et' => 'Descripción'],
            ]],
            'proyectos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'titulo', 'req' => true, 'et' => 'Título'],
                ['n' => 'descripcion', 'req' => true, 'et' => 'Descripción'],
                ['n' => 'carrera', 'et' => 'Carrera', 'ref' => 'carreras'],
                ['n' => 'semestre', 'et' => 'Semestre', 'ref' => 'semestres'],
                ['n' => 'autoresExt', 'et' => 'Colaboradores'],
            ]],
            /* ===== buzón de avisos de Secretaría (2026-09-11) ===== */
            'avisos' => ['id' => 'codigo', 'campos' => [
                ['n' => 'titulo', 'req' => true, 'et' => 'Título'],
                ['n' => 'mensaje', 'req' => true, 'et' => 'Mensaje'],
                ['n' => 'categoria', 'req' => true, 'et' => 'Categoría', 'opciones' => ['Informativo','Urgente','Fechas','Académico','Pagos','Prácticas']],
                ['n' => 'rolDestino', 'et' => 'Rol destino', 'opciones' => ['Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante','Egresado']],
                ['n' => 'vigenciaHasta', 'tipo' => 'date', 'et' => 'Vigencia hasta'],
                ['n' => 'destinatarios', 'tipo' => 'array', 'et' => 'Destinatarios'],
            ]],
            /* expedientes de egresados (2026-09-14) */
            'expedientes' => ['id' => 'codigo', 'campos' => [
                ['n' => 'estudiante', 'req' => true, 'et' => 'Estudiante'],
                ['n' => 'carrera', 'req' => true, 'et' => 'Carrera'],
                ['n' => 'fechaApertura', 'tipo' => 'date', 'et' => 'Fecha de apertura'],
            ]],
            'requisitosCatalogo' => ['id' => 'codigo', 'campos' => [
                ['n' => 'codigo', 'req' => true, 'pk' => true, 'mayus' => true, 'et' => 'Código'],
                ['n' => 'categoria', 'req' => true, 'et' => 'Categoría', 'opciones' => ['Documentos administrativos','Documentos académicos','Pagos']],
                ['n' => 'nombreRequisito', 'req' => true, 'et' => 'Requisito'],
                ['n' => 'rolAutorizado', 'req' => true, 'et' => 'Rol autorizado', 'opciones' => ['Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante']],
                ['n' => 'activo', 'req' => true, 'tipo' => 'bool', 'et' => 'Activo'],
            ]],
        ];
    }

    public static function def(string $entidad): ?array
    {
        $defs = self::definiciones();
        return $defs[$entidad] ?? null;
    }

    /** Limpia texto igual que limpiarTexto() del store */
    public static function limpiar($v): string
    {
        return trim((string)($v ?? ''));
    }

    /**
     * Valida datos contra la definición. $idExcluir para unicidad en updates.
     * ESPEJO de Store.validar() (js/datos/store.js:99-144).
     */
    public static function validar(string $entidad, array $datos, ?string $idExcluir = null): array
    {
        $def = self::def($entidad);
        if (!$def) return ['ok' => false, 'errores' => ['Entidad desconocida: ' . $entidad]];
        $errores = [];
        $tabla = Tablas::tabla($entidad);
        $idCampo = Tablas::campo($def['id']);
        $modoInsert = $idExcluir === null;

        foreach ($def['campos'] as $c) {
            if (!empty($c['soloInsert']) && !$modoInsert) continue;
            $n = $c['n'];
            $v = $datos[$n] ?? null;
            if (($c['tipo'] ?? '') === 'bool') $v = !empty($v);
            else $v = self::limpiar($v);

            if (!empty($c['req']) && ($v === '' || $v === null)) {
                $errores[] = $c['et'] . ' es obligatorio';
                continue;
            }
            if ($v === '' || $v === null) continue;

            $tipo = $c['tipo'] ?? 'string';
            if ($tipo === 'number') {
                if (!is_numeric($v)) { $errores[] = $c['et'] . ' debe ser numérico'; continue; }
                $num = (float)$v;
                if (isset($c['min']) && $num < $c['min']) $errores[] = $c['et'] . ' debe ser ≥ ' . $c['min'];
                if (isset($c['max']) && $num > $c['max']) $errores[] = $c['et'] . ' debe ser ≤ ' . $c['max'];
            }
            if ($tipo === 'date' && !preg_match('/^\d{4}-\d{2}-\d{2}$/', $v)) $errores[] = $c['et'] . ' debe tener formato de fecha';
            if ($tipo === 'time' && !preg_match('/^\d{2}:\d{2}$/', $v)) $errores[] = $c['et'] . ' debe tener formato de hora';
            if ($tipo === 'email' && !preg_match('/^[^\s@]+@[^\s@]+\.[^\s@]+$/', $v)) $errores[] = $c['et'] . ' no es válido';
            if (!empty($c['patron']) && !preg_match($c['patron'], $v)) $errores[] = $c['et'] . ' no tiene el formato correcto';
            if (!empty($c['opciones']) && !in_array($v, $c['opciones'], true)) $errores[] = $c['et'] . ' no está en la lista permitida';
            if ($tipo === 'array' && !is_array($datos[$n] ?? null)) $errores[] = $c['et'] . ' debe ser una lista';

            /* unicidad de PK manual */
            if (!empty($c['pk'])) {
                $col = Tablas::campo($n);
                $existe = Database::escalar("SELECT COUNT(*) FROM `$tabla` WHERE `$col` = ?", [$v]);
                if ($existe && (string)$existe !== '0' && $v !== $idExcluir) {
                    $errores[] = 'El código ' . $v . ' ya existe';
                }
            }
            /* unicidad declarada (usuario, DNI) */
            if (!empty($c['unico'])) {
                $col = Tablas::campo($n);
                $sql = "SELECT COUNT(*) FROM `$tabla` WHERE `$col` = ?";
                $params = [$v];
                if ($idExcluir !== null) { $sql .= " AND `$idCampo` <> ?"; $params[] = $idExcluir; }
                if ((int)Database::escalar($sql, $params) > 0) {
                    $errores[] = self::msgUnico($entidad, $n, $v);
                }
            }
            /* referencia FK existe */
            if (!empty($c['ref'])) {
                $tablaRef = Tablas::tabla($c['ref']);
                $idRef = Tablas::campo(Tablas::defId($c['ref']));
                if ((int)Database::escalar("SELECT COUNT(*) FROM `$tablaRef` WHERE `$idRef` = ?", [$v]) === 0) {
                    $errores[] = $c['et'] . ' no existe (' . $v . ')';
                }
            }
        }
        return ['ok' => count($errores) === 0, 'errores' => $errores];
    }

    private static function msgUnico(string $entidad, string $campo, string $v): string
    {
        if ($entidad === 'estudiantes' && $campo === 'dni') return 'El DNI ya está registrado';
        if ($entidad === 'usuarios' && $campo === 'usuario') return 'El nombre de usuario ya existe';
        return 'El valor de ' . $campo . ' ya existe (' . $v . ')';
    }
}
