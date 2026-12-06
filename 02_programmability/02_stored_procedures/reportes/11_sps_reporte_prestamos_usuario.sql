USE BibliotecaFEI
GO

/* Procedimiento: dbo.sps_reporte_prestamos_usuario
Objetivo: Préstamos por usuario; definir filtros y tratamiento de usuarios sin préstamos.
Autor: Ingeniero de Calidad (QA) | Requerimientos/RN: RF-06, RNF-01 / RN-08
Parámetros, tipos y valores permitidos:
  - @identificador NVARCHAR(20) = NULL: Matrícula de estudiante (ej. 'S23012345') o número de personal de maestro (4 a 10 dígitos). NULL consulta todos.
  - @tipoUsuario NVARCHAR(20) = NULL: Filtro por rol ('Estudiante' o 'Maestro'). NULL incluye ambos.
  - @soloConPrestamos BIT = 0: 0 incluye usuarios sin préstamos (conteo en 0); 1 filtra solo usuarios con al menos un préstamo.

Resultado:
  - identificador, tipoUsuario, nombreCompleto, correo, campus, totalPrestamos, prestamosActivos, prestamosRenovados, prestamosDevueltos, totalEjemplaresPrestados, ultimoPrestamo.
Validaciones, errores y permisos requeridos:
  - Valida que @tipoUsuario pertenezca a ('Estudiante', 'Maestro') si no es NULL (Error 50000).
  - Requiere permiso EXECUTE (otorgado a usrBibliotecario, usrAlumno y usrDocente).
Prueba válida, frontera e inválida:
  - Válida: EXEC dbo.sps_reporte_prestamos_usuario @tipoUsuario = N'Estudiante', @soloConPrestamos = 0;
  - Frontera: EXEC dbo.sps_reporte_prestamos_usuario @identificador = N'S99999999', @soloConPrestamos = 0; (usuario inexistente o sin préstamos devuelve 0 filas / conteo en 0).
  - Inválida: EXEC dbo.sps_reporte_prestamos_usuario @tipoUsuario = N'Externo'; (arroja error 50000).
*/

CREATE OR ALTER PROCEDURE dbo.sps_reporte_prestamos_usuario
    @identificador    NVARCHAR(20) = NULL,
    @tipoUsuario      NVARCHAR(20) = NULL,
    @soloConPrestamos BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF @tipoUsuario IS NOT NULL AND @tipoUsuario NOT IN (N'Estudiante', N'Maestro')
    BEGIN
        RAISERROR(N'El parámetro @tipoUsuario debe ser ''Estudiante'', ''Maestro'' o NULL.', 16, 1);
    END;

    WITH UsuariosUnificados AS (
        SELECT
            e.matricula AS identificador,
            N'Estudiante' AS tipoUsuario,
            CONCAT(pf.nombrePila, N' ', pf.apellidoP, ISNULL(N' ' + pf.apellidoM, N'')) AS nombreCompleto,
            pf.correo,
            c.regionEscolar AS campus,
            e.matricula,
            CAST(NULL AS NVARCHAR(20)) AS numPersonal
        FROM dbo.Estudiantes e
        INNER JOIN dbo.PersonasFei pf ON e.idPersona_FK = pf.idPersona
        INNER JOIN dbo.Campus c ON pf.idCampus_FK = c.idCampus

        UNION ALL

        SELECT
            m.numPersonal AS identificador,
            N'Maestro' AS tipoUsuario,
            CONCAT(pf.nombrePila, N' ', pf.apellidoP, ISNULL(N' ' + pf.apellidoM, N'')) AS nombreCompleto,
            pf.correo,
            c.regionEscolar AS campus,
            CAST(NULL AS NVARCHAR(20)) AS matricula,
            m.numPersonal
        FROM dbo.Maestros m
        INNER JOIN dbo.PersonasFei pf ON m.idPersona_FK = pf.idPersona
        INNER JOIN dbo.Campus c ON pf.idCampus_FK = c.idCampus
    ),
    DetallesPorPrestamo AS (
        SELECT
            dp.idPrestamo_FK,
            COUNT(dp.codigoBarras_FK) AS cantidadEjemplares,
            MAX(dp.fechaPrestamo) AS fechaUltima
        FROM dbo.DetallesPrestamos dp
        GROUP BY dp.idPrestamo_FK
    )
    SELECT
        u.identificador,
        u.tipoUsuario,
        u.nombreCompleto,
        u.correo,
        u.campus,
        SUM(CASE WHEN p.idPrestamo IS NOT NULL THEN 1 ELSE 0 END) AS totalPrestamos,
        SUM(CASE WHEN p.estadoPrestamo = N'Activo'   THEN 1 ELSE 0 END) AS prestamosActivos,
        SUM(CASE WHEN p.estadoPrestamo = N'Renovado' THEN 1 ELSE 0 END) AS prestamosRenovados,
        SUM(CASE WHEN p.estadoPrestamo = N'Devuelto' THEN 1 ELSE 0 END) AS prestamosDevueltos,
        ISNULL(SUM(dpp.cantidadEjemplares), 0) AS totalEjemplaresPrestados,
        MAX(dpp.fechaUltima) AS ultimoPrestamo
    FROM UsuariosUnificados u
    LEFT JOIN dbo.Prestamos p
        ON (u.matricula IS NOT NULL AND p.matricula_FK = u.matricula)
        OR (u.numPersonal IS NOT NULL AND p.numPersonal_FK = u.numPersonal)
    LEFT JOIN DetallesPorPrestamo dpp
        ON p.idPrestamo = dpp.idPrestamo_FK
    WHERE (@identificador IS NULL OR u.identificador = @identificador)
      AND (@tipoUsuario IS NULL OR u.tipoUsuario = @tipoUsuario)
    GROUP BY
        u.identificador,
        u.tipoUsuario,
        u.nombreCompleto,
        u.correo,
        u.campus
    HAVING (@soloConPrestamos = 0 OR SUM(CASE WHEN p.idPrestamo IS NOT NULL THEN 1 ELSE 0 END) > 0)
    ORDER BY totalPrestamos DESC, u.nombreCompleto ASC;
END;
GO 
