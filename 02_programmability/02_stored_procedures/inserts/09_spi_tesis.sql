USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_tesis
Objetivo: Alta de trabajos recepcionales y tesis de posgrado en Recursos, Tesis, Editoriales, Autores, RecursosAutores y Ejemplares.
Autor: Especialista en DML | Requerimientos/RN: REQ-04, REQ-07 / RN-01, RN-02, RN-04
Parámetros, tipos y valores permitidos:
  @clasificacionTesis NVARCHAR(50) (único, no vacío), 
  @titulo NVARCHAR(200) (no vacío),
  @grado NVARCHAR(50) ('Licenciatura', 'Especialidad', 'Maestría', 'Doctorado'),
  @anio INT (1950-2026), 
  @fechaPublicacion DATE (opcional),
  @institucion NVARCHAR(100) (por defecto 'Universidad Veracruzana'),
  @nombreAutor NVARCHAR(60), 
  @apellidoPAutor NVARCHAR(60), 
  @apellidoMAutor NVARCHAR(60) (opcional),
  @codigoBarras NVARCHAR(50) (único), 
  @numeroCopia INT (>= 1), 
  @ubicacion NVARCHAR(100)
  
Resultado:
  Devuelve idRecursoGenerado, clasificacionRegistrada y ejemplarRegistrado
Validaciones, errores y permisos requeridos:
  Valida unicidad de clasificacionTesis (PK_Tesis), dominio de grado académico (CK_Tesis_grado),
  nombres de autor sin dígitos y código de barras único. Requiere permiso EXECUTE (rol usrBiblioteca)
Prueba válida, frontera e inválida:
  - Válida: Tesis de 'Licenciatura' con clasificación 'EC550', autor válido y código de barras 'FEI-TS-001'
  - Frontera: Tesis con grado 'Doctorado' y año límite = 1967 o 2027
  - Inválida: Tesis con grado 'Diplomado' o clasificación duplicada (rechazado por CK_Tesis_grado / PK_Tesis)
*/

CREATE OR ALTER PROCEDURE dbo.spi_tesis
    @clasificacionTesis NVARCHAR(50),
    @titulo NVARCHAR(200),
    @grado NVARCHAR(50),
    @anio INT = NULL,
    @fechaPublicacion DATE = NULL,
    @institucion NVARCHAR(100) = N'Universidad Veracruzana',
    @nombreAutor NVARCHAR(60),
    @apellidoPAutor NVARCHAR(60),
    @apellidoMAutor NVARCHAR(60) = NULL,
    @codigoBarras NVARCHAR(50),
    @numeroCopia INT = 1,
    @ubicacion NVARCHAR(100) = N'Sala de Tesis FEI'
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Buscar o crear Editorial / Institución Académica
        DECLARE @idEditorial INT;
        SELECT @idEditorial = idEditorial FROM Editoriales WHERE nombreEditorial = @institucion;
        IF @idEditorial IS NULL
        BEGIN
            INSERT INTO Editoriales (nombreEditorial) VALUES (@institucion);
            SET @idEditorial = SCOPE_IDENTITY();
        END

        -- 2. Calcular siguiente idRecurso e insertar en Recursos
        DECLARE @nuevoIdRecurso INT;
        SELECT @nuevoIdRecurso = ISNULL(MAX(idRecurso), 0) + 1 FROM Recursos;

        INSERT INTO Recursos (idRecurso, clasificacion, anio, fechaPublicacion, titulo, edicion, idEditorial_FK)
        VALUES (@nuevoIdRecurso, @clasificacionTesis, @anio, @fechaPublicacion, @titulo, 1, @idEditorial);

        -- 3. Insertar en la especialización ISA Tesis
        INSERT INTO Tesis (clasificacionTesis, grado, idRecurso_FK)
        VALUES (@clasificacionTesis, @grado, @nuevoIdRecurso);

        -- 4. Buscar o crear Autor y vincular en RecursosAutores
        DECLARE @idAutor INT;
        SELECT @idAutor = idAutor FROM Autores
        WHERE nombrePila = @nombreAutor AND apellidoP = @apellidoPAutor
          AND ISNULL(apellidoM, N'') = ISNULL(@apellidoMAutor, N'');

        IF @idAutor IS NULL
        BEGIN
            SELECT @idAutor = ISNULL(MAX(idAutor), 0) + 1 FROM Autores;
            INSERT INTO Autores (idAutor, nombrePila, apellidoP, apellidoM)
            VALUES (@idAutor, @nombreAutor, @apellidoPAutor, @apellidoMAutor);
        END

        INSERT INTO RecursosAutores (idAutor_FK, idRecurso_FK)
        VALUES (@idAutor, @nuevoIdRecurso);

        -- 5. Registrar ejemplar físico en inventario
        INSERT INTO Ejemplares (codigoBarras, idRecurso_FK, numeroCopia, precio, estadoEjemplar, ubicacion)
        VALUES (@codigoBarras, @nuevoIdRecurso, @numeroCopia, 0.00, N'Disponible', @ubicacion);

        COMMIT TRANSACTION;

        SELECT @nuevoIdRecurso AS idRecursoGenerado,
               @clasificacionTesis AS clasificacionRegistrada,
               @codigoBarras AS ejemplarRegistrado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO