-- ============================================================================
-- VISTAS SQL — cálculos agregados del sistema (reemplazan loops JS)
-- ============================================================================

USE gestion_estudiantes;

-- Matrículas ocupadas por carrera/turno/semestre (Matriculas.ocupadas)
CREATE OR REPLACE VIEW vw_ocupadas AS
SELECT semestre, carrera, turno, COUNT(*) AS ocupadas
FROM matriculas
WHERE estado = 'Matriculado'
GROUP BY semestre, carrera, turno;

-- % asistencia por curso y estudiante (Academico.porcentajePorCurso)
CREATE OR REPLACE VIEW vw_asistencia_curso AS
SELECT a.estudiante, a.unidad, a.semestre,
       COUNT(*) AS total,
       SUM(a.estado IN ('Presente','Tardanza')) AS asistidas,
       ROUND(100 * SUM(a.estado IN ('Presente','Tardanza')) / COUNT(*)) AS porcentaje
FROM asistencias a
GROUP BY a.estudiante, a.unidad, a.semestre;

-- Promedio ponderado por créditos (Academico.promedioPonderado)
CREATE OR REPLACE VIEW vw_promedio_ponderado AS
SELECT n.estudiante, n.semestre,
       ROUND(SUM(n.nota * u.creditos) / NULLIF(SUM(u.creditos), 0), 2) AS promedio
FROM notas n
JOIN unidades_didacticas u ON u.codigo = n.unidad
WHERE n.estado <> 'Pendiente'
GROUP BY n.estudiante, n.semestre;

-- Participación de encuestas (Academico.reporteDeEncuesta)
CREATE OR REPLACE VIEW vw_encuesta_participacion AS
SELECT e.codigo, e.curso, e.semestre,
       COUNT(er.codigo) AS respuestas,
       ROUND(100 * COUNT(er.codigo) / NULLIF((SELECT COUNT(*)
          FROM matricula_cursos mc
          JOIN matriculas m ON m.codigo = mc.matricula
          WHERE mc.unidad = e.curso AND m.semestre = e.semestre AND m.estado <> 'Anulada'), 0)) AS participacion
FROM encuestas e
LEFT JOIN encuestas_respuestas er ON er.encuesta = e.codigo
GROUP BY e.codigo, e.curso, e.semestre;
