USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spa_fecha_prestamo
Objetivo: Actualizar fechas de préstamo mediante renovación (+7 días desde GETDATE()) o devolución de ejemplar, recalculando vencimiento, estado y días de atraso.
Autor: Especialista en DML | Requerimientos/RN: REQ-07, REQ-09, REQ-10 / RN-05, RN-08, RN-09, RN-10
Parámetros, tipos y valores permitidos:
  @idPrestamo_FK INT (préstamo existente y no cerrado),
  @codigoBarras_FK NVARCHAR(50) (ejemplar asociado al préstamo),
  @tipoOperacion NVARCHAR(20) ('Renovacion' o 'Devolucion'),
  @fechaReferencia DATETIME (fecha derivada de GETDATE(); si es NULL toma GETDATE()).

Resultado:
  Devuelve idPrestamo, codigoBarras, operacionRealizada, estadoPrestamo, fechaPrestamo,
  fechaDevolucionEsperada, fechaDevolucionReal, diasRetraso y multaEstimada.
Validaciones, errores y permisos requeridos:
  - Verifica existencia del detalle de préstamo y que no haya sido devuelto previamente.
  - En 'Renovacion': valida numeroRenovaciones < 1, solicitud en tiempo (fechaCorte <= fechaDevolucionEsperada) y usuario sin bloqueo activo (RN-09).
  - En 'Devolucion': valida fechaDevolucionReal >= fechaPrestamo, libera el ejemplar a 'Disponible' y calcula días de mora ($1.00/día).
  Requiere permiso EXECUTE (rol usrBiblioteca).
Prueba válida, frontera e inválida:
  - Válida: Renovar préstamo activo antes de su vencimiento -> extiende +7 días y sube numeroRenovaciones a 1.
  - Frontera: Devolver ejemplar exactamente el día de fechaDevolucionEsperada -> 0 días de retraso y $0.00 de multa.
  - Inválida: Intentar una segunda renovación o renovar un préstamo ya vencido/devuelto.
*/

CREATE OR ALTER PROCEDURE dbo.spa_fecha_prestamo
    @idPrestamo_FK INT,
    @codigoBarras_FK NVARCHAR(50),
    @tipoOperacion NVARCHAR(20),
    @fechaReferencia DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        IF @fechaReferencia IS NULL
            SET @fechaReferencia = GETDATE();

        DECLARE @fechaCorte DATE = CAST(@fechaReferencia AS DATE);

        IF @tipoOperacion NOT IN (N'Renovacion', N'Devolucion')
        BEGIN
            RAISERROR(N'Error: @tipoOperacion debe ser ''Renovacion'' o ''Devolucion''.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 1. Obtener datos actuales del préstamo y su detalle
        DECLARE @fechaPrestamo DATE,
                @fechaEsperada DATE,
                @fechaReal DATE,
                @renovaciones INT,
                @matricula NVARCHAR(20),
                @numPersonal NVARCHAR(20);

        SELECT
            @fechaPrestamo = DP.fechaPrestamo,
            @fechaEsperada = DP.fechaDevolucionEsperada,
            @fechaReal = DP.fechaDevolucionReal,
            @renovaciones = P.numeroRenovaciones,
            @matricula = P.matricula_FK,
            @numPersonal = P.numPersonal_FK
        FROM DetallesPrestamos DP
        INNER JOIN Prestamos P ON DP.idPrestamo_FK = P.idPrestamo
        WHERE DP.idPrestamo_FK = @idPrestamo_FK
          AND DP.codigoBarras_FK = @codigoBarras_FK;

        IF @fechaPrestamo IS NULL
        BEGIN
            RAISERROR(N'Error: No existe el detalle de préstamo especificado.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @fechaReal IS NOT NULL
        BEGIN
            RAISERROR(N'Error: Este préstamo ya fue cerrado con fecha de devolución previa.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 2. Ejecutar operación solicitada
        IF @tipoOperacion = N'Renovacion'
        BEGIN
            -- RN-09: Máximo 1 renovación
            IF @renovaciones >= 1
            BEGIN
                RAISERROR(N'Error: El préstamo ya alcanzó el límite máximo de 1 renovación (RN-09).', 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- RN-09: Debe solicitarse en tiempo y forma (antes o el mismo día del vencimiento)
            IF @fechaCorte > @fechaEsperada
            BEGIN
                RAISERROR(N'Error: No se puede renovar un préstamo vencido; debe solicitarse antes o el día del vencimiento (RN-09).', 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- RN-09 / RN-11: Validar que el usuario no tenga bloqueo ni adeudos pendientes >= $50.00
            DECLARE @tieneBloqueo BIT = 0, @adeudoPendiente FLOAT = 0;
            SELECT
                @tieneBloqueo = ISNULL(MAX(CAST(S.bloqueoSistema AS INT)), 0),
                @adeudoPendiente = ISNULL(SUM(CASE WHEN S.estadoSancion = N'Pendiente' THEN S.monto ELSE 0 END), 0)
            FROM Prestamos P
            INNER JOIN Sanciones S ON P.idPrestamo = S.idPrestamo_FK
            WHERE (@matricula IS NOT NULL AND P.matricula_FK = @matricula)
               OR (@numPersonal IS NOT NULL AND P.numPersonal_FK = @numPersonal);

            IF @tieneBloqueo = 1 OR @adeudoPendiente >= 50.00
            BEGIN
                RAISERROR(N'Error: El usuario tiene bloqueo activo o multas pendientes >= $50.00 y no puede renovar (RN-09).', 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- Extender 7 días adicionales a partir de la fecha de ejecución
            SET @fechaEsperada = DATEADD(DAY, 7, @fechaCorte);

            UPDATE DetallesPrestamos
            SET fechaDevolucionEsperada = @fechaEsperada
            WHERE idPrestamo_FK = @idPrestamo_FK
              AND codigoBarras_FK = @codigoBarras_FK;

            UPDATE Prestamos
            SET numeroRenovaciones = numeroRenovaciones + 1,
                estadoPrestamo = N'Renovado'
            WHERE idPrestamo = @idPrestamo_FK;
        END
        ELSE -- @tipoOperacion = N'Devolucion'
        BEGIN
            IF @fechaCorte < @fechaPrestamo
            BEGIN
                RAISERROR(N'Error: La fecha de devolución no puede ser anterior a la fecha de préstamo.', 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END

            DECLARE @diasMora INT = CASE
                WHEN @fechaCorte > @fechaEsperada THEN DATEDIFF(DAY, @fechaEsperada, @fechaCorte)
                ELSE 0
            END;

            UPDATE DetallesPrestamos
            SET fechaDevolucionReal = @fechaCorte
            WHERE idPrestamo_FK = @idPrestamo_FK
              AND codigoBarras_FK = @codigoBarras_FK;

            UPDATE Prestamos
            SET estadoPrestamo = CASE WHEN @diasMora > 0 THEN N'Vencido' ELSE N'Devuelto' END
            WHERE idPrestamo = @idPrestamo_FK;

            -- RN-05: Liberar el ejemplar en inventario
            UPDATE Ejemplares
            SET estadoEjemplar = N'Disponible'
            WHERE codigoBarras = @codigoBarras_FK;
        END

        COMMIT TRANSACTION;

        -- 3. Devolver resumen actualizado para evidencia en el notebook
        SELECT
            P.idPrestamo,
            DP.codigoBarras_FK AS codigoBarras,
            @tipoOperacion AS operacionRealizada,
            P.estadoPrestamo,
            P.numeroRenovaciones,
            DP.fechaPrestamo,
            DP.fechaDevolucionEsperada,
            DP.fechaDevolucionReal,
            CASE
                WHEN DP.fechaDevolucionReal IS NOT NULL AND DP.fechaDevolucionReal > DP.fechaDevolucionEsperada
                    THEN DATEDIFF(DAY, DP.fechaDevolucionEsperada, DP.fechaDevolucionReal)
                WHEN DP.fechaDevolucionReal IS NULL AND @fechaCorte > DP.fechaDevolucionEsperada
                    THEN DATEDIFF(DAY, DP.fechaDevolucionEsperada, @fechaCorte)
                ELSE 0
            END AS diasRetraso,
            CASE
                WHEN DP.fechaDevolucionReal IS NOT NULL AND DP.fechaDevolucionReal > DP.fechaDevolucionEsperada
                    THEN DATEDIFF(DAY, DP.fechaDevolucionEsperada, DP.fechaDevolucionReal) * 1.00
                ELSE 0.00
            END AS multaSugerida
        FROM Prestamos P
        INNER JOIN DetallesPrestamos DP ON P.idPrestamo = DP.idPrestamo_FK
        WHERE P.idPrestamo = @idPrestamo_FK
          AND DP.codigoBarras_FK = @codigoBarras_FK;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO