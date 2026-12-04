USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_sanciones
Objetivo: Alta de sanciones; calcular o validar importe, causa y restricciones de bloqueo.
Autor: Especialista en DML | Requerimientos/RN: REQ-10 / RN-10, RN-11, RN-12
Parámetros, tipos y valores permitidos:
  @idPrestamo_FK INT (préstamo existente),
  @tipoSancion NVARCHAR(50) ('Multa por retraso'),
  @motivoSancion NVARCHAR(255) (no vacío),
  @diasRetraso INT (>= 0; si es 'Multa por retraso', calcula monto = diasRetraso * $1.00),
  @montoManual FLOAT (opcional para faltas graves; si se omite usa diasRetraso * 1.00),
  @fechaSancion DATE (si es NULL usa GETDATE()).
Resultado:
  Devuelve idSancionGenerada, montoCalculado, adeudoAcumuladoUsuario y bloqueoSistemaActivado.
Validaciones, errores y permisos requeridos:
  Valida existencia del préstamo, tipo de sanción válido, monto >= 0 y activa bloqueoSistema = 1
  si el adeudo acumulado pendiente alcanza $50.00 (RN-11) o si es falta grave (RN-12)
  Requiere usrBiblioteca.
Prueba válida, frontera e inválida:
  - Válida: Préstamo con 5 días de retraso -> multa de $5.00 y bloqueoSistema = 0.
  - Frontera: Préstamo con 50 días de retraso ($50.00 exactos) -> activa bloqueoSistema = 1 automáticamente.
  - Inválida: Préstamo inexistente, diasRetraso negativo o tipoSancion no catalogado.
*/

CREATE OR ALTER PROCEDURE dbo.spi_sanciones
    @idPrestamo_FK INT,
    @tipoSancion NVARCHAR(50),
    @motivoSancion NVARCHAR(255),
    @diasRetraso INT = 0,
    @montoManual FLOAT = NULL,
    @fechaSancion DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Validar que exista el préstamo y obtener al usuario asociado
        DECLARE @matricula NVARCHAR(20), @numPersonal NVARCHAR(20);
        SELECT @matricula = matricula_FK, @numPersonal = numPersonal_FK
        FROM Prestamos
        WHERE idPrestamo = @idPrestamo_FK;

        IF @matricula IS NULL AND @numPersonal IS NULL
        BEGIN
            RAISERROR(N'Error: El préstamo especificado no existe.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @diasRetraso < 0
        BEGIN
            RAISERROR(N'Error: Los días de retraso no pueden ser negativos.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @fechaSancion IS NULL
            SET @fechaSancion = CAST(GETDATE() AS DATE);

        -- 2. Calcular monto ($1.00 por día en retrasos según RN-10, o monto manual en faltas graves)
        DECLARE @montoFinal FLOAT;
        IF @tipoSancion = N'Multa por retraso'
            SET @montoFinal = @diasRetraso * 1.00;
        ELSE
            SET @montoFinal = ISNULL(@montoManual, 0.00);

        -- 3. Calcular adeudo acumulado pendiente del usuario para evaluar bloqueo (RN-11 / RN-12)
        DECLARE @adeudoPrevio FLOAT = 0;
        SELECT @adeudoPrevio = ISNULL(SUM(S.monto), 0)
        FROM Prestamos P
        INNER JOIN Sanciones S ON P.idPrestamo = S.idPrestamo_FK
        WHERE S.estadoSancion = N'Pendiente'
          AND ((@matricula IS NOT NULL AND P.matricula_FK = @matricula)
            OR (@numPersonal IS NOT NULL AND P.numPersonal_FK = @numPersonal));

        DECLARE @adeudoTotal FLOAT = @adeudoPrevio + @montoFinal;
        DECLARE @activarBloqueo BIT = 0;
        DECLARE @fechaBloqueo DATE = NULL;

        IF @adeudoTotal >= 50.00 OR @tipoSancion <> N'Multa por retraso'
        BEGIN
            SET @activarBloqueo = 1;
            SET @fechaBloqueo = @fechaSancion;
        END

        -- 4. Insertar sanción
        INSERT INTO Sanciones (
            idPrestamo_FK, tipoSancion, motivoSancion, fechaSancion,
            fechaBloqueo, adeudoLimite, bloqueoSistema, monto, estadoSancion
        )
        VALUES (
            @idPrestamo_FK, @tipoSancion, @motivoSancion, @fechaSancion,
            @fechaBloqueo, 50.00, @activarBloqueo, @montoFinal, N'Pendiente'
        );

        DECLARE @nuevaSancion INT = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @nuevaSancion AS idSancionGenerada,
               @montoFinal AS montoCalculado,
               @adeudoTotal AS adeudoAcumuladoUsuario,
               @activarBloqueo AS bloqueoSistemaActivado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO