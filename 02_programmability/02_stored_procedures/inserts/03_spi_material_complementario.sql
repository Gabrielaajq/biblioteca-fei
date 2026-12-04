USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_material_complementario
Objetivo: Alta de material complementario y su ejemplar físico
Autor: Especialista en DML | Requerimientos/RN: REQ-06, REQ-07 / RN-01, RN-04
Parámetros, tipos y valores permitidos:
  @idFolio NVARCHAR(50) (único), 
  @clasificacion NVARCHAR(50), 
  @titulo NVARCHAR(200),
  @anio INT (1950-2026), 
  @url NVARCHAR(255) (NULL o http/https), 
  @nombreEditorial NVARCHAR(100),
  @nombreAutor NVARCHAR(60), 
  @apellidoPAutor NVARCHAR(60), 
  @apellidoMAutor NVARCHAR(60),
  @codigoBarras NVARCHAR(50), 
  @numeroCopia INT (>= 1),
  @ubicacion NVARCHAR(100)
Resultado: Devuelve idRecursoGenerado, idFolio y codigoBarras.
Validaciones, errores y permisos requeridos:
  Valida folio único, URL válida si no es nula y código de barras único
  Requiere rol usrBiblioteca.
Prueba válida, frontera e inválida:
  - Válida: Manual de prácticas con folio 'MC-001' y URL 'https://uv.mx/manual'.
  - Frontera: Material complementario físico con @url = NULL (permitido por CK_MaterialesComplementarios_url).
  - Inválida: Material con @url = 'www.sinprotocolo.com' (rechazado por CHECK).
*/

CREATE OR ALTER PROCEDURE dbo.spi_material_complementario
    @idFolio NVARCHAR(50),
    @clasificacion NVARCHAR(50),
    @titulo NVARCHAR(200),
    @anio INT = NULL,
    @url NVARCHAR(255) = NULL,
    @nombreEditorial NVARCHAR(100),
    @nombreAutor NVARCHAR(60),
    @apellidoPAutor NVARCHAR(60),
    @apellidoMAutor NVARCHAR(60) = NULL,
    @codigoBarras NVARCHAR(50),
    @numeroCopia INT = 1,
    @ubicacion NVARCHAR(100) = N'Estantería Material Complementario'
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
        VALUES (@nuevoIdRecurso, @clasificacion, @anio, @titulo, 1, @idEditorial);

        INSERT INTO MaterialesComplementarios (idFolio, url, idRecurso_FK)
        VALUES (@idFolio, @url, @nuevoIdRecurso);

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
        VALUES (@codigoBarras, @nuevoIdRecurso, @numeroCopia, 0.00, N'Disponible', @ubicacion);

        COMMIT TRANSACTION;
        SELECT @nuevoIdRecurso AS idRecursoGenerado, @idFolio AS folioRegistrado, @codigoBarras AS ejemplarRegistrado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO