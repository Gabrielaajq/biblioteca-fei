USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_videos
Objetivo: Alta de videos y su ejemplar en inventario.
Autor: Especialista en DML | Requerimientos/RN: REQ-01..REQ-07 / RN-01, RN-04
Parámetros, tipos y valores permitidos:
  @idClasificador NVARCHAR(50) (único), 
  @clasificacion NVARCHAR(50), 
  @titulo NVARCHAR(200),
  @formato NVARCHAR(30) ('DVD', 'Blu-ray', 'MP4', 'VHS', 'Digital'), 
  @anio INT (1950-2026),
  @nombreEditorial NVARCHAR(100), 
  @nombreAutor NVARCHAR(60), 
  @apellidoPAutor NVARCHAR(60),
  @apellidoMAutor NVARCHAR(60), 
  @codigoBarras NVARCHAR(50), 
  @numeroCopia INT (>= 1), 
  @ubicacion NVARCHAR(100)

Resultado: Devuelve idRecursoGenerado, idClasificador y codigoBarras
Validaciones, errores y permisos requeridos:
  Valida dominio de formato mediante CK_Videos_formato y unicidad de idClasificador
  Requiere rol usrBiblioteca.
Prueba válida, frontera e inválida:
  - Válida: Video documental en formato 'DVD' con clasificador 'VID-001'
  - Frontera: Video en formato 'VHS' (valor límite del catálogo permitido)
  - Inválida: Video con formato 'AVI' o 'MKV' (rechazado por CK_Videos_formato)
*/

CREATE OR ALTER PROCEDURE dbo.spi_videos
    @idClasificador NVARCHAR(50),
    @clasificacion NVARCHAR(50),
    @titulo NVARCHAR(200),
    @formato NVARCHAR(30),
    @anio INT = NULL,
    @nombreEditorial NVARCHAR(100),
    @nombreAutor NVARCHAR(60),
    @apellidoPAutor NVARCHAR(60),
    @apellidoMAutor NVARCHAR(60) = NULL,
    @codigoBarras NVARCHAR(50),
    @numeroCopia INT = 1,
    @ubicacion NVARCHAR(100) = N'Mediateca FEI'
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

        INSERT INTO Videos (idClasificador, formato, idRecurso_FK)
        VALUES (@idClasificador, @formato, @nuevoIdRecurso);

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
        SELECT @nuevoIdRecurso AS idRecursoGenerado, @idClasificador AS clasificadorVideo, @codigoBarras AS ejemplarRegistrado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO