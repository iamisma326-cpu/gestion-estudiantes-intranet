<?php
/* Codigos.php — generación de códigos secuenciales (reemplaza Store.siguienteId).
   Se integra a la transacción del handler si ya hay una abierta (SELECT ... FOR UPDATE). */

final class Codigos
{
    /** Siguiente código simple: E0013, R0007, T0006... */
    public static function siguiente(string $entidad): string
    {
        $fila = self::reservar($entidad);
        return $fila['prefijo'] . str_pad((string)$fila['siguiente'], (int)$fila['ancho'], '0', STR_PAD_LEFT);
    }

    /** Código compuesto de matrícula: MAT-2026I-004 (semestre sin guión) */
    public static function matricula(string $semestre): string
    {
        $fila = self::reservar('matriculas');
        $sufijoSem = str_replace('-', '', $semestre);
        return $fila['prefijo'] . $sufijoSem . '-' . str_pad((string)$fila['siguiente'], (int)$fila['ancho'], '0', STR_PAD_LEFT);
    }

    /**
     * Reserva el siguiente número con FOR UPDATE.
     * Si el caller ya abrió una transacción, se une a ella (el caller hace commit/rollback);
     * si no, abre y cierra la suya propia.
     */
    private static function reservar(string $entidad): array
    {
        $pdo = Database::pdo();
        $externa = $pdo->inTransaction();
        if (!$externa) $pdo->beginTransaction();
        try {
            $st = $pdo->prepare("SELECT prefijo, ancho, siguiente FROM secuencias_codigo WHERE entidad = ? FOR UPDATE");
            $st->execute([$entidad]);
            $fila = $st->fetch(PDO::FETCH_ASSOC);
            if (!$fila) throw new RuntimeException("Secuencia no configurada: $entidad");
            $num = (int)$fila['siguiente'];
            $pdo->prepare("UPDATE secuencias_codigo SET siguiente = siguiente + 1 WHERE entidad = ?")->execute([$entidad]);
            if (!$externa) $pdo->commit();
        } catch (Throwable $e) {
            if (!$externa && $pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        return ['prefijo' => $fila['prefijo'], 'ancho' => (int)$fila['ancho'], 'siguiente' => $num];
    }

    /** Re-sincroniza una secuencia con el máximo existente (uso en migrador) */
    public static function sincronizar(string $entidad): void
    {
        $tabla = Tablas::tabla($entidad);
        $prefijo = Database::escalar("SELECT prefijo FROM secuencias_codigo WHERE entidad = ?", [$entidad]) ?? '';
        $max = Database::escalar(
            "SELECT MAX(CAST(SUBSTRING_INDEX(codigo, '-', -1) AS UNSIGNED)) FROM `$tabla` WHERE codigo LIKE ?",
            [$prefijo . '%']
        );
        $siguiente = max(1, (int)$max + 1);
        Database::ejecutar(
            "UPDATE secuencias_codigo SET siguiente = ? WHERE entidad = ?",
            [$siguiente, $entidad]
        );
    }
}
