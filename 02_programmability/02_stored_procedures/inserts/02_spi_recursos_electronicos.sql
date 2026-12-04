USE BibliotecaFEI;
GO

/* Procedimiento: dbo.spi_recursos_electronicos
Objetivo: Alta de recursos electrónicos digitales 
Autor: Especialista en DML | Requerimientos/RN: REQ-05 / RN-01, RN-04 (excepción digital)
Parámetros, tipos y valores permitidos:
  @idFolio NVARCHAR(50) (único), 
  @clasificacion NVARCHAR(50), 
  @titulo NVARCHAR(200),
  @anio INT (1950-2026), 
  @url NVARCHAR(255) (debe iniciar con http:// o https://),
  @plataformaEditorial NVARCHAR(100), 
  @nombreAutor NVARCHAR(60), 
  @apellidoPAutor NVARCHAR(60), 
  @apellidoMAutor NVARCHAR(60)

Resultado: Devuelve idRecursoGenerado y idFolio registrado
Validaciones, errores y permisos requeridos:
  Valida formato http:// o https:// mediante CK_RecursosElectronicos_url y folio único
  Requiere rol usrBiblioteca
Prueba válida, frontera e inválida:
  - Válida: Recurso de Biblioteca Virtual UV con URL 'https://bidi.uv.mx/recurso01'
  - Frontera: URL iniciando exactamente con 'http://' 
  - Inválida: URL con 'ftp://archivo.uv.mx' o sin protocolo (rechazada por CK_RecursosElectronicos_url)
*/

CREATE OR ALTER PROCEDURE dbo.spi_recursos_electronicos
    @idFolio NVARCHAR(50),
    @clasificacion NVARCHAR(50),
    @titulo NVARCHAR(200),
    @anio INT = NULL,
    @url NVARCHAR(255),
    @plataformaEditorial NVARCHAR(100) = N'Biblioteca Virtual UV',
    @nombreAutor NVARCHAR(60),
    @apellidoPAutor NVARCHAR(60),
    @apellidoMAutor NVARCHAR(60) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @idEditorial INT;
        SELECT @idEditorial = idEditorial FROM Editoriales WHERE nombreEditorial = @plataformaEditorial;
        IF @idEditorial IS NULL
        BEGIN
            INSERT INTO Editoriales (nombreEditorial) VALUES (@plataformaEditorial);
            SET @idEditorial = SCOPE_IDENTITY();
        END

        DECLARE @nuevoIdRecurso INT;
        SELECT @nuevoIdRecurso = ISNULL(MAX(idRecurso), 0) + 1 FROM Recursos;

        INSERT INTO Recursos (idRecurso, clasificacion, anio, titulo, edicion, idEditorial_FK)
        VALUES (@nuevoIdRecurso, @clasificacion, @anio, @titulo, 1, @idEditorial);

        INSERT INTO RecursosElectronicos (idFolio, url, idRecurso_FK)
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

        COMMIT TRANSACTION;
        SELECT @nuevoIdRecurso AS idRecursoGenerado, @idFolio AS folioRegistrado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO