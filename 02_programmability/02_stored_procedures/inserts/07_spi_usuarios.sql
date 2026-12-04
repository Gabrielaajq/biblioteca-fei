USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_usuarios
Objetivo: Alta transaccional de usuarios FEI (PersonasFei, Telefonos y especialización ISA en Estudiantes o Maestros).
Autor: Especialista en DML | Requerimientos/RN: REQ-08 / RN-06, RN-PROY-03 (10 alumnos y 5 maestros reales)
Parámetros, tipos y valores permitidos:
  @tipoUsuario NVARCHAR(20) ('Estudiante' o 'Maestro'), 
  @correo NVARCHAR(100) (único con formato email),
  @nombrePila NVARCHAR(60), 
  @apellidoP NVARCHAR(60), 
  @apellidoM NVARCHAR(60),
  @fechaNacimiento DATE (edad >= 15 años), 
  @idCampus_FK INT, 
  @numeroCelular NVARCHAR(20) (10 dígitos o +lada),
  @matricula NVARCHAR(20) (S + 8 dígitos, si Estudiante), 
  @semestre INT (1-12, si Estudiante),
  @numPersonal NVARCHAR(20) (4-10 dígitos, si Maestro), 
  @areaLaboral NVARCHAR(100, si Maestro)
Resultado: Devuelve idPersonaGenerado, tipoUsuario y claveInstitucional
Validaciones, errores y permisos requeridos:
  Valida tipo de usuario, existencia de matrícula o número de personal según rol y CHECKs de tabla
  Requiere usrBiblioteca.
Prueba válida, frontera e inválida:
  - Válida: Estudiante con matrícula 'S22014589', semestre 5 y teléfono '2281457890'
  - Frontera: Estudiante en semestre 1 o 12, o maestro con numPersonal de 5 dígitos
  - Inválida: Estudiante con matrícula 'A123' o correo duplicado (rechazado por CHECK / UNIQUE).
*/

CREATE OR ALTER PROCEDURE dbo.spi_usuarios
    @tipoUsuario NVARCHAR(20),
    @correo NVARCHAR(100),
    @nombrePila NVARCHAR(60),
    @apellidoP NVARCHAR(60),
    @apellidoM NVARCHAR(60) = NULL,
    @fechaNacimiento DATE = NULL,
    @idCampus_FK INT = 1,
    @numeroCelular NVARCHAR(20) = NULL,
    @matricula NVARCHAR(20) = NULL,
    @semestre INT = NULL,
    @numPersonal NVARCHAR(20) = NULL,
    @areaLaboral NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        IF @tipoUsuario NOT IN (N'Estudiante', N'Maestro')
        BEGIN
            RAISERROR(N'Error: @tipoUsuario debe ser ''Estudiante'' o ''Maestro''.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @tipoUsuario = N'Estudiante' AND (@matricula IS NULL OR LEN(@matricula) = 0)
        BEGIN
            RAISERROR(N'Error: Debe proporcionar una matrícula válida para el estudiante.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @tipoUsuario = N'Maestro' AND (@numPersonal IS NULL OR LEN(@numPersonal) = 0)
        BEGIN
            RAISERROR(N'Error: Debe proporcionar un número de personal válido para el maestro.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        DECLARE @nuevoIdPersona INT;
        SELECT @nuevoIdPersona = ISNULL(MAX(idPersona), 0) + 1 FROM PersonasFei;

        INSERT INTO PersonasFei (
            idPersona, correo, nombrePila, apellidoP, apellidoM, fechaNacimiento, idCampus_FK
        )
        VALUES (
            @nuevoIdPersona, @correo, @nombrePila, @apellidoP, @apellidoM, @fechaNacimiento, @idCampus_FK
        );

        IF @numeroCelular IS NOT NULL AND LEN(@numeroCelular) > 0
        BEGIN
            INSERT INTO Telefonos (idPersona_FK, numeroCelular)
            VALUES (@nuevoIdPersona, @numeroCelular);
        END

        IF @tipoUsuario = N'Estudiante'
        BEGIN
            INSERT INTO Estudiantes (matricula, semestre, idPersona_FK)
            VALUES (UPPER(@matricula), @semestre, @nuevoIdPersona);
        END
        ELSE
        BEGIN
            INSERT INTO Maestros (numPersonal, areaLaboral, idPersona_FK)
            VALUES (@numPersonal, @areaLaboral, @nuevoIdPersona);
        END

        COMMIT TRANSACTION;
        SELECT @nuevoIdPersona AS idPersonaGenerado,
               @tipoUsuario AS tipoUsuario,
               COALESCE(UPPER(@matricula), @numPersonal) AS claveInstitucional;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO