USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_prestamos
Objetivo: Alta de préstamos; validar elegibilidad, disponibilidad, límites, adeudos y plazos.
Autor: Especialista en DML | Requerimientos/RN: REQ-09 / RN-03, RN-05, RN-08, RN-11, RN-PROY-01
Parámetros, tipos y valores permitidos:
  @matricula_FK NVARCHAR(20) (NULL si es maestro), 
  @numPersonal_FK NVARCHAR(20) (NULL si es estudiante),
  @codigoBarras_FK NVARCHAR(50) (ejemplar existente y Disponible),
  @fechaPrestamo DATE (dentro de ventana 2026-11-15 a 2026-12-15; si es NULL usa GETDATE())
Resultado:
  Devuelve idPrestamoGenerado, codigoBarras_FK, fechaPrestamo y fechaDevolucionEsperada (+7 días)
Validaciones, errores y permisos requeridos:
  1) Arco exclusivo (solo estudiante o solo maestro)
  2) Elegibilidad: usuario existente, sin bloqueoSistema = 1 y adeudo pendiente < $50.00.
  3) Material: rechaza préstamo externo de LibrosReferencia (RN-03).
  4) Disponibilidad: ejemplar debe estar en estado 'Disponible' (RN-05).
  5) Límite: máximo 3 préstamos activos simultáneos por usuario.
  6) Ventana temporal: fechaPrestamo entre '2026-11-15' y '2026-12-15' (RN-PROY-01).
  Requiere permiso EXECUTE (rol usrBiblioteca).
Prueba válida, frontera e inválida:
  - Válida: Estudiante activo sin multas solicita libro Disponible el '2026-12-01' -> vencimiento '2026-12-08'.
  - Frontera: Préstamo iniciado exactamente el '2026-11-15' o '2026-12-15', o usuario con $49.00 de multa.
  - Inválida: Ejemplar ya 'Prestado', Libro de Referencia, usuario con adeudo >= $50.00 o fecha fuera de rango.
*/

CREATE OR ALTER PROCEDURE dbo.spi_prestamos
    @matricula_FK NVARCHAR(20) = NULL,
    @numPersonal_FK NVARCHAR(20) = NULL,
    @codigoBarras_FK NVARCHAR(50),
    @fechaPrestamo DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Validar arco exclusivo de usuario (estudiante o maestro)
        IF (@matricula_FK IS NOT NULL AND @numPersonal_FK IS NOT NULL)
           OR (@matricula_FK IS NULL AND @numPersonal_FK IS NULL)
        BEGIN
            RAISERROR(N'Error: Debe especificar exactamente una matrícula de estudiante o un número de personal de maestro.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 2. Validar existencia del usuario
        IF @matricula_FK IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Estudiantes WHERE matricula = @matricula_FK)
        BEGIN
            RAISERROR(N'Error: La matrícula del estudiante no existe.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @numPersonal_FK IS NOT NULL AND NOT EXISTS (SELECT 1 FROM Maestros WHERE numPersonal = @numPersonal_FK)
        BEGIN
            RAISERROR(N'Error: El número de personal del maestro no existe.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 3. Validar ventana de fechas del proyecto (2026-11-15 a 2026-12-15)
        IF @fechaPrestamo IS NULL
            SET @fechaPrestamo = CAST(GETDATE() AS DATE);

        IF @fechaPrestamo < '2026-11-15' OR @fechaPrestamo > '2026-12-15'
        BEGIN
            RAISERROR(N'Error: La fecha de préstamo debe estar entre 2026-11-15 y 2026-12-15 (RN-PROY-01).', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 4. Validar disponibilidad y tipo de material del ejemplar
        DECLARE @idRecurso INT, @estadoEjemplar NVARCHAR(30);
        SELECT @idRecurso = idRecurso_FK, @estadoEjemplar = estadoEjemplar
        FROM Ejemplares
        WHERE codigoBarras = @codigoBarras_FK;

        IF @idRecurso IS NULL
        BEGIN
            RAISERROR(N'Error: El código de barras del ejemplar no existe.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @estadoEjemplar <> N'Disponible'
        BEGIN
            RAISERROR(N'Error: El ejemplar no está disponible para préstamo (RN-05).', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF EXISTS (SELECT 1 FROM LibrosReferencia WHERE idRecurso_FK = @idRecurso)
        BEGIN
            RAISERROR(N'Error: Los Libros de Referencia son de consulta exclusiva en sala (RN-03).', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 5. Validar elegibilidad: sin bloqueo activo ni adeudos pendientes >= $50.00 (RN-11)
        DECLARE @tieneBloqueo BIT = 0;
        DECLARE @adeudoTotal FLOAT = 0;

        SELECT
            @tieneBloqueo = ISNULL(MAX(CAST(S.bloqueoSistema AS INT)), 0),
            @adeudoTotal = ISNULL(SUM(CASE WHEN S.estadoSancion = N'Pendiente' THEN S.monto ELSE 0 END), 0)
        FROM Prestamos P
        INNER JOIN Sanciones S ON P.idPrestamo = S.idPrestamo_FK
        WHERE (@matricula_FK IS NOT NULL AND P.matricula_FK = @matricula_FK)
           OR (@numPersonal_FK IS NOT NULL AND P.numPersonal_FK = @numPersonal_FK);

        IF @tieneBloqueo = 1 OR @adeudoTotal >= 50.00
        BEGIN
            RAISERROR(N'Error: Usuario bloqueado o con adeudo pendiente igual o superior a $50.00 (RN-11).', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 6. Validar límite máximo de 3 préstamos activos simultáneos
        DECLARE @prestamosActivos INT = 0;
        SELECT @prestamosActivos = COUNT(*)
        FROM Prestamos
        WHERE estadoPrestamo IN (N'Activo', N'Renovado', N'Vencido')
          AND ((@matricula_FK IS NOT NULL AND matricula_FK = @matricula_FK)
            OR (@numPersonal_FK IS NOT NULL AND numPersonal_FK = @numPersonal_FK));

        IF @prestamosActivos >= 3
        BEGIN
            RAISERROR(N'Error: El usuario alcanzó el límite máximo de 3 préstamos activos simultáneos.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- 7. Registrar préstamo (+7 días de plazo según RN-08) y marcar ejemplar como Prestado
        DECLARE @fechaVencimiento DATE = DATEADD(DAY, 7, @fechaPrestamo);
        DECLARE @nuevoIdPrestamo INT;

        INSERT INTO Prestamos (numPersonal_FK, matricula_FK, estadoPrestamo, numeroRenovaciones)
        VALUES (@numPersonal_FK, @matricula_FK, N'Activo', 0);

        SET @nuevoIdPrestamo = SCOPE_IDENTITY();

        INSERT INTO DetallesPrestamos (idPrestamo_FK, codigoBarras_FK, fechaPrestamo, fechaDevolucionEsperada, fechaDevolucionReal)
        VALUES (@nuevoIdPrestamo, @codigoBarras_FK, @fechaPrestamo, @fechaVencimiento, NULL);

        UPDATE Ejemplares
        SET estadoEjemplar = N'Prestado'
        WHERE codigoBarras = @codigoBarras_FK;

        COMMIT TRANSACTION;

        SELECT @nuevoIdPrestamo AS idPrestamoGenerado,
               @codigoBarras_FK AS codigoBarras,
               @fechaPrestamo AS fechaPrestamo,
               @fechaVencimiento AS fechaDevolucionEsperada;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO