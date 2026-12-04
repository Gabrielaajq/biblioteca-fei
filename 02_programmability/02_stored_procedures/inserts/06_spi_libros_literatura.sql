USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_libros_literatura
Objetivo: Alta de libros de literatura y recreación intelectual junto con su ejemplar físico.
Autor: Especialista en DML | Requerimientos/RN: REQ-03, REQ-07 / RN-01, RN-02, RN-04
Parámetros, tipos y valores permitidos:
  @isbn NVARCHAR(20) (10 o 13 dígitos), 
  @clasificacion NVARCHAR(50), 
  @titulo NVARCHAR(200),
  @edicion INT (>= 1), 
  @anio INT (1950-2026), 
  @nombreEditorial NVARCHAR(100),
  @nombreAutor NVARCHAR(60), 
  @apellidoPAutor NVARCHAR(60), 
  @apellidoMAutor NVARCHAR(60),
  @codigoBarras NVARCHAR(50), 
  @numeroCopia INT (>= 1), 
  @precio FLOAT (>= 0), 
  @ubicacion NVARCHAR(100)
Resultado: Devuelve idRecursoGenerado, isbn y codigoBarras.
Validaciones, errores y permisos requeridos:
  Valida ISBN (10 o 13 dígitos), autor sin números en nombre/apellidos y código de barras único
  Requiere usrBiblioteca.
Prueba válida, frontera e inválida:
  - Válida: Novela literaria con autor sin apellido materno (@apellidoMAutor = NULL) e ISBN válido
  - Frontera: Libro de literatura con edición = 1 y año = 2026
  - Inválida: Autor con dígitos en nombrePila (rechazado por CK_Autores_nombreValido)
*/

CREATE OR ALTER PROCEDURE dbo.spi_libros_literatura
    @isbn NVARCHAR(20),
    @clasificacion NVARCHAR(50),
    @titulo NVARCHAR(200),
    @edicion INT = 1,
    @anio INT = NULL,
    @nombreEditorial NVARCHAR(100),
    @nombreAutor NVARCHAR(60),
    @apellidoPAutor NVARCHAR(60),
    @apellidoMAutor NVARCHAR(60) = NULL,
    @codigoBarras NVARCHAR(50),
    @numeroCopia INT = 1,
    @precio FLOAT = NULL,
    @ubicacion NVARCHAR(100) = N'Sala de Literatura FEI'
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @idEditorial INT;
        SELECT @idEditorial = idEditorial FROM Editoriales WHERE nombreEditorial = @nombreEditorial;
        IF @idEditorial IS NULL
        BEGIN
            INSERT INTO Editoriales (nombreEditorial) VALUES (@nombreEditorial);
            SET @idEditorial = SCOPE_IDENTITY();
        END

        DECLARE @nuevoIdRecurso INT;
        SELECT @nuevoIdRecurso = ISNULL(MAX(idRecurso), 0) + 1 FROM Recursos;

        INSERT INTO Recursos (idRecurso, clasificacion, anio, titulo, edicion, idEditorial_FK)
        VALUES (@nuevoIdRecurso, @clasificacion, @anio, @titulo, @edicion, @idEditorial);

        INSERT INTO LibrosLiteratura (isbn, idRecurso_FK)
        VALUES (@isbn, @nuevoIdRecurso);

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

        INSERT INTO Ejemplares (codigoBarras, idRecurso_FK, numeroCopia, precio, estadoEjemplar, ubicacion)
        VALUES (@codigoBarras, @nuevoIdRecurso, @numeroCopia, @precio, N'Disponible', @ubicacion);

        COMMIT TRANSACTION;
        SELECT @nuevoIdRecurso AS idRecursoGenerado, @isbn AS isbnRegistrado, @codigoBarras AS ejemplarRegistrado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO