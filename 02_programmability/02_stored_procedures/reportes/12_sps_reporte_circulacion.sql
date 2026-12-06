USE BibliotecaFEI;
GO

/* Procedimiento: dbo.sps_reporte_circulacion
Objetivo: Circulación de materiales; definir periodo, agrupación y conteos sin duplicados.
Autor: Ingeniero de Calidad (QA) | Requerimientos/RN: RF-02, RF-06 / RN-05, RN-08
Parámetros, tipos y valores permitidos:
  - @fechaInicio DATE = NULL: Fecha inicial del periodo de préstamos (inclusive). NULL sin límite inferior.
  - @fechaFin DATE = NULL: Fecha final del periodo de préstamos (inclusive). NULL sin límite superior.
  - @clasificacion NVARCHAR(50) = NULL: Filtro por clasificación bibliográfica exacta. NULL consulta todas.
Resultado/columnas o identificador de salida:
  - clasificacion, totalTitulos, totalEjemplares, disponibles, prestados, reservados, perdidos, prestamosEnPeriodo, ejemplaresCirculadosPeriodo, pendientesDevolucion, tasaRotacionPorcentaje.
Validaciones, errores y permisos requeridos:
  - Valida que @fechaInicio <= @fechaFin cuando ambos parámetros se proporcionan (Error 50000).
  - Separa inventario y movimientos en CTEs independientes antes del JOIN para evitar multiplicar existencias.
  - Requiere permiso EXECUTE (otorgado a usrBibliotecario, usrAlumno y usrDocente).
Prueba válida, frontera e inválida:
  - Válida: EXEC dbo.sps_reporte_circulacion @fechaInicio = '2026-01-01', @fechaFin = '2026-12-31';
  - Frontera: EXEC dbo.sps_reporte_circulacion @fechaInicio = '2026-12-05', @fechaFin = '2026-12-05'; (mismo día inicio/fin).
  - Inválida: EXEC dbo.sps_reporte_circulacion @fechaInicio = '2026-12-31', @fechaFin = '2026-01-01'; (arroja error 50000).
*/

CREATE OR ALTER PROCEDURE dbo.sps_reporte_circulacion
    @fechaInicio   DATE = NULL,
    @fechaFin      DATE = NULL,
    @clasificacion NVARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @fechaInicio IS NOT NULL AND @fechaFin IS NOT NULL AND @fechaInicio > @fechaFin
    BEGIN
        RAISERROR(N'La fecha de inicio (@fechaInicio) no puede ser mayor que la fecha de fin (@fechaFin).', 16, 1);
    END;

    WITH InventarioClasificacion AS (
        SELECT
            r.clasificacion,
            COUNT(DISTINCT r.idRecurso) AS totalTitulos,
            COUNT(ej.codigoBarras) AS totalEjemplares,
            SUM(CASE WHEN ej.estadoEjemplar = N'Disponible' THEN 1 ELSE 0 END) AS disponibles,
            SUM(CASE WHEN ej.estadoEjemplar = N'Prestado'   THEN 1 ELSE 0 END) AS prestados,
            SUM(CASE WHEN ej.estadoEjemplar = N'Reservado'  THEN 1 ELSE 0 END) AS reservados,
            SUM(CASE WHEN ej.estadoEjemplar = N'Perdido'    THEN 1 ELSE 0 END) AS perdidos
        FROM dbo.Recursos r
        LEFT JOIN dbo.Ejemplares ej ON r.idRecurso = ej.idRecurso_FK
        WHERE (@clasificacion IS NULL OR r.clasificacion = @clasificacion)
        GROUP BY r.clasificacion
    ),
    MovimientosClasificacion AS (
        SELECT
            r.clasificacion,
            COUNT(DISTINCT dp.idPrestamo_FK) AS prestamosEnPeriodo,
            COUNT(dp.codigoBarras_FK) AS ejemplaresCirculadosPeriodo,
            SUM(CASE WHEN dp.fechaDevolucionReal IS NULL THEN 1 ELSE 0 END) AS pendientesDevolucion
        FROM dbo.Recursos r
        INNER JOIN dbo.Ejemplares ej ON r.idRecurso = ej.idRecurso_FK
        INNER JOIN dbo.DetallesPrestamos dp ON ej.codigoBarras = dp.codigoBarras_FK
        WHERE (@clasificacion IS NULL OR r.clasificacion = @clasificacion)
          AND (@fechaInicio IS NULL OR dp.fechaPrestamo >= @fechaInicio)
          AND (@fechaFin IS NULL OR dp.fechaPrestamo <= @fechaFin)
        GROUP BY r.clasificacion
    )
    SELECT
        inv.clasificacion,
        inv.totalTitulos,
        inv.totalEjemplares,
        inv.disponibles,
        inv.prestados,
        inv.reservados,
        inv.perdidos,
        ISNULL(mov.prestamosEnPeriodo, 0) AS prestamosEnPeriodo,
        ISNULL(mov.ejemplaresCirculadosPeriodo, 0) AS ejemplaresCirculadosPeriodo,
        ISNULL(mov.pendientesDevolucion, 0) AS pendientesDevolucion,
        CASE
            WHEN inv.totalEjemplares > 0
                THEN CAST(ROUND((ISNULL(mov.ejemplaresCirculadosPeriodo, 0) * 100.0) / inv.totalEjemplares, 2) AS DECIMAL(10, 2))
            ELSE CAST(0.00 AS DECIMAL(10, 2))
        END AS tasaRotacionPorcentaje
    FROM InventarioClasificacion inv
    LEFT JOIN MovimientosClasificacion mov
        ON inv.clasificacion = mov.clasificacion
    ORDER BY ejemplaresCirculadosPeriodo DESC, inv.clasificacion ASC;
END;
GO