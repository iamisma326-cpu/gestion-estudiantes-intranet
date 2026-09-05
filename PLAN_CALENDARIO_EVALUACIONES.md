# Plan: Calendario de Evaluaciones por Curso

## Resumen
Nuevo módulo que permite al **Docente** configurar las fechas de evaluación
(Parcial 1, Parcial 2, Examen Final, Proyecto Final) de cada curso asignado,
y al **Estudiante** ver un calendario consolidado de todas sus evaluaciones
del semestre activo ordenado por fecha.

---

## 1. Entidad nueva: `evaluaciones`

Archivo: `js/datos/esquema.js`

```js
evaluaciones: {
  id: "codigo",
  campos: [
    { n: "codigo",       req: true, et: "Código" },
    { n: "unidad",       req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
    { n: "semestre",     req: true, ref: "semestres", et: "Semestre" },
    { n: "tipo",         req: true, opciones: ["Parcial 1","Parcial 2","Examen Final","Proyecto Final"], et: "Tipo" },
    { n: "fecha",        req: true, tipo: "date", et: "Fecha" },
    { n: "horaInicio",   et: "Hora inicio" },
    { n: "horaFin",      et: "Hora fin" },
    { n: "peso",         tipo: "number", min: 0, max: 100, et: "Peso (%)" },
    { n: "observaciones", et: "Observaciones" },
    { n: "creadoPor",    et: "Creado por" }
  ]
}
```

Reglas de negocio:
- Una evaluación se identifica por (unidad + semestre + tipo).
  No puede haber dos "Parcial 1" del mismo curso en el mismo semestre.
- `peso` (%) es opcional pero útil para el cálculo ponderado futuro
  (ej: Parcial 1 = 20%, Parcial 2 = 20%, Examen Final = 30%, Proyecto Final = 30%).
- Solo el docente asignado al curso puede crear/editar/eliminar evaluaciones.
- Secretaría/Admin pueden ver pero no modificar.

---

## 2. Lógica de negocio: `Academico` (extensión en `js/negocio/academico.js`)

Métodos nuevos:

```js
/* evaluaciones de un curso en el semestre activo */
evaluacionesDe(codUnidad, semestre)
  → Store.leer("evaluaciones").filter(e => e.unidad === codUnidad && (!semestre || e.semestre === semestre))

/* evaluaciones de TODOS los cursos donde está matriculado el estudiante */
evaluacionesDelEstudiante(codEstudiante, semestre)
  → obtiene los cursos del estudiante desde sus matrículas
  → filtra evaluaciones de esos cursos
  → ordena por fecha ascendente

/* crear o actualizar (upsert por unidad+semestre+tipo) */
guardarEvaluacion(datos)
  → busca si ya existe una con la misma (unidad+semestre+tipo)
  → si existe: actualiza fecha/hora/peso/observaciones
  → si no: inserta nueva con código auto
  → registra en bitácora

/* eliminar */
eliminarEvaluacion(codigo)
  → elimina por código
  → registra en bitácora
```

---

## 3. Vista Docente — nueva pestaña "Mis evaluaciones" (`js/ui/vistas/docente.js`)

Entrada nueva en la ruta del docente:

```
render(cont, params):
  params[0] === "evaluaciones" → _evaluaciones(cont, params[1])
```

**Pantalla principal** (`_evaluaciones(cont, codUnidad)`):
- Si no hay `codUnidad`: muestra tabla de cursos asignados con botón "Gestionar evaluaciones" por curso.
- Si hay `codUnidad`:
  - Tabla de las 4 evaluaciones (Parcial 1, Parcial 2, Ex. Final, Proy. Final) con:
    - Fecha (campo date editable)
    - Hora inicio / fin (campos time opcionales)
    - Peso % (campo number)
    - Observaciones (texto)
    - Botón "Guardar" por fila
  - Si la evaluación ya tiene fecha → muestra la fecha guardada y botones "Editar" / "Eliminar".
  - Si no tiene fecha → muestra "Sin programar" + botón "Programar".
  - Validación: fecha no puede ser anterior a hoy al crear nueva.

**En la tabla de Mis Cursos** (_cursos):
- Añadir botón "Evaluaciones" junto a Notas, Asistencias, Encuestas:
  ```
  '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/evaluaciones/' + h.unidad + '">Evaluaciones</a>'
  ```

---

## 4. Vista Estudiante — pestaña nueva "Evaluaciones" (`js/ui/vistas/academica.js`)

La vista Académica del estudiante tiene 5 pestañas actuales.
Se añade una 6ta: **"Mis evaluaciones"**.

**Contenido de la pestaña:**
- Si no hay evaluaciones programadas: "No hay evaluaciones programadas para tus cursos."
- Si hay:
  - **Vista calendario/tabla**: ordenada por fecha, columnas:
    - Fecha
    - Hora
    - Curso (nombre de la unidad didáctica)
    - Tipo (Parcial 1 / Parcial 2 / Ex. Final / Proy. Final)
    - Peso %
    - Observaciones
    - Estado: "Pendiente" / "Hoy" / "Pasada" (calculado según fecha vs hoy)
  - Filtro por curso (select con los cursos del estudiante).
  - Si la fecha es hoy → chip amarillo "HOY".
  - Si la fecha ya pasó → chip gris "Realizada".
  - Si falta ≤3 días → chip azul "Próxima".

---

## 5. Semillas demo (`js/datos/semillas.js`)

Versión: 2.7.0 → 2.8.0

Datos demo para el curso ADS01 (Algoritmos y Estructura de Datos):
```js
Store.escribir("evaluaciones", [
  { codigo: "EV0001", unidad: "ADS01", semestre: "2026-I", tipo: "Parcial 1",
    fecha: "2026-05-15", horaInicio: "08:00", horaFin: "10:00", peso: 20,
    observaciones: "Tema 1-4", creadoPor: "D001", ... },
  { codigo: "EV0002", unidad: "ADS01", semestre: "2026-I", tipo: "Parcial 2",
    fecha: "2026-06-20", horaInicio: "08:00", horaFin: "10:00", peso: 20,
    observaciones: "Tema 5-8", creadoPor: "D001", ... },
  { codigo: "EV0003", unidad: "ADS01", semestre: "2026-I", tipo: "Examen Final",
    fecha: "2026-07-15", horaInicio: "08:00", horaFin: "11:00", peso: 30,
    observaciones: "", creadoPor: "D001", ... },
  { codigo: "EV0004", unidad: "ADS01", semestre: "2026-I", tipo: "Proyecto Final",
    fecha: "2026-07-10", peso: 30,
    observaciones: "Entrega en grupo de 3", creadoPor: "D001", ... },
  { codigo: "EV0005", unidad: "COM01", semestre: "2026-I", tipo: "Parcial 1",
    fecha: "2026-05-16", peso: 20, creadoPor: "D001", ... },
  { codigo: "EV0006", unidad: "COM01", semestre: "2026-I", tipo: "Parcial 2",
    fecha: "2026-06-21", peso: 20, creadoPor: "D001", ... },
  { codigo: "EV0007", unidad: "COM01", semestre: "2026-I", tipo: "Examen Final",
    fecha: "2026-07-16", peso: 30, creadoPor: "D001", ... },
  { codigo: "EV0008", unidad: "COM01", semestre: "2026-I", tipo: "Proyecto Final",
    fecha: "2026-07-11", peso: 30, creadoPor: "D001", ... }
]);
```

---

## 6. Menú y navegación

### autenticacion.js — menuPorRol()
```js
{ id: "mis-cursos",  et: "Mis cursos",  roles: ["Docente"] }  // ya existe
// La pestaña "Evaluaciones" vive DENTRO de mis-cursos (no es entrada nueva)
```

No se añade entrada nueva al menú. Las evaluaciones se acceden desde:
- **Docente**: Mis cursos → [curso] → Evaluaciones
- **Estudiante**: Académica → pestaña "Mis evaluaciones"

---

## 7. Tests (`tests/pruebas-logicas.js`)

Tests nuevos (~6):
1. "Docente puede crear evaluación para su curso" — guardarEvaluacion con datos completos, verificar upsert.
2. "No duplica evaluación (upsert)" — crear Parcial 1, crear de nuevo con fecha distinta, verificar 1 registro.
3. "Docente no puede crear evaluación de curso ajeno" — verificar que solo el docente asignado puede.
4. "Estudiante ve evaluaciones de sus cursos matriculados" — evaluacionesDelEstudiante devuelve las de ADS01 y COM01.
5. "Evaluaciones ordenadas por fecha" — verificar orden cronológico.
6. "Eliminar evaluación" — crear y eliminar, verificar que ya no existe.
7. "Pesos parciales" — verificar que el peso se almacena correctamente.

---

## 8. Archivos a modificar/crear

| Archivo | Acción |
|---|---|
| `js/datos/esquema.js` | + entidad `evaluaciones` |
| `js/negocio/academico.js` | + métodos evaluacionesDe, evaluacionesDelEstudiante, guardarEvaluacion, eliminarEvaluacion |
| `js/ui/vistas/docente.js` | + ruta evaluaciones, botón "Evaluaciones" en _cursos, vista _evaluaciones |
| `js/ui/vistas/academica.js` | + pestaña "Mis evaluaciones" con tabla/calendar |
| `js/datos/semillas.js` | + 8 evaluaciones demo, bump 2.8.0 |
| `tests/pruebas-logicas.js` | + ~7 tests |

---

## 9. Orden de implementación

1. `esquema.js` — agregar entidad evaluaciones
2. `academico.js` — lógica de negocio (CRUD + consultas)
3. `docente.js` — vista de gestión de evaluaciones por curso
4. `academica.js` — pestaña "Mis evaluaciones" para el estudiante
5. `semillas.js` — datos demo + bump versión
6. `tests/pruebas-logicas.js` — tests de regresión
7. Verificar sintaxis + ejecutar tests + commit + push
