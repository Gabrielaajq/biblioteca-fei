USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_libros
Objetivo: Alta de libros generales 
Autor: Especialista en DML | Requerimientos/RN: REQ-01, REQ-07 / RN-01, RN-02, RN-04
Parámetros, tipos y valores permitidos:
  @isbn NVARCHAR(20) (10 o 13 dígitos), 
  @clasificacion NVARCHAR(50) (no vacío),
  @titulo NVARCHAR(200) (no vacío), 
  @edicion INT (>= 1), 
  @anio INT (1950-2026),
  @nombreEditorial NVARCHAR(100), 
  @nombreAutor NVARCHAR(60), 
  @apellidoPAutor NVARCHAR(60),
  @apellidoMAutor NVARCHAR(60) (opcional), 
  @codigoBarras NVARCHAR(50) (único),
  @numeroCopia INT (>= 1), 
  @precio FLOAT (>= 0), 
  @ubicacion NVARCHAR(100)

Resultado: Devuelve idRecursoGenerado y codigoBarras registrado
Validaciones, errores y permisos requeridos:
  Valida ISBN único, campos obligatorios y restricciones CHECK de tablas.
  Requiere permiso EXECUTE (rol usrBiblioteca).
Prueba válida, frontera e inválida:
  - Válida: Libro con ISBN de 13 dígitos, clasificación válida y código de barras nuevo
  - Frontera: Libro con ISBN de 10 dígitos exactos y año = 1950 o 2026
  - Inválida: Libro con ISBN repetido o de 5 dígitos (rechazado por PK_Libros / CK_Libros_isbn)
*/

CREATE OR ALTER PROCEDURE dbo.spi_libros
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
    @ubicacion NVARCHAR(100) = N'Estantería General'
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

        INSERT INTO Libros (isbn, idRecurso_FK)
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