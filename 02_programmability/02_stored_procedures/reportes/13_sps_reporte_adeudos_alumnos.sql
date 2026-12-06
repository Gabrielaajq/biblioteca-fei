USE BibliotecaFEI;
GO

/* Procedimiento: dbo.sps_reporte_adeudos_alumnos
Objetivo: Adeudos de alumnos; definir corte, saldo y tratamiento de sanciones pagadas.
Autor: Ingeniero de Calidad (QA) | Requerimientos/RN: RF-05, RF-06 / RN-06, RN-08
Parámetros, tipos y valores permitidos:
  - @fechaCorte DATE = NULL: Fecha límite para evaluar sanciones registradas (fechaSancion <= @fechaCorte). Si es NULL, usa la fecha actual del sistema.
  - @matricula NVARCHAR(20) = NULL: Matrícula UV específica (formato S########). NULL consulta todos los estudiantes.
  - @soloConAdeudo BIT = 1: 1 muestra solo alumnos con saldo pendiente > 0; 0 incluye alumnos con sanciones pagadas/condonadas o sin adeudos.
Resultado/columnas o identificador de salida:
  - fechaCorteAplicada, matricula, nombreCompleto, correo, semestre, campus, totalSanciones, sancionesPendientes, sancionesPagadas, sancionesCondonadas, saldoPendiente, montoPagado, montoCondonado, bloqueoActivo, estadoCuenta.
Validaciones, errores y permisos requeridos:
  - Valida formato de matrícula UV ('[Ss][0-9]{8}') cuando @matricula no es NULL (Error 50000).
  - Distingue montos en estado 'Pendiente' (saldo exigible) de 'Pagada' y 'Condonada' (histórico liquidado).
  - Requiere permiso EXECUTE (otorgado a usrBibliotecario).
Prueba válida, frontera e inválida:
  - Válida: EXEC dbo.sps_reporte_adeudos_alumnos @fechaCorte = '2026-12-05', @soloConAdeudo = 1;
  - Frontera: EXEC dbo.sps_reporte_adeudos_alumnos @fechaCorte = '2026-12-05', @soloConAdeudo = 0; (incluye alumnos cuyas sanciones ya están en estado 'Pagada' o 'Condonada' con saldoPendiente = 0).
  - Inválida: EXEC dbo.sps_reporte_adeudos_alumnos @matricula = N'12345'; (arroja error 50000 por formato inválido).
*/
CREATE OR ALTER PROCEDURE dbo.sps_reporte_adeudos_alumnos
    @fechaCorte    DATE = NULL,
    @matricula     NVARCHAR(20) = NULL,
    @soloConAdeudo BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @corteEfectivo DATE = ISNULL(@fechaCorte, CAST(GETDATE() AS DATE));

    IF @matricula IS NOT NULL AND @matricula NOT LIKE '[Ss][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
    BEGIN
        RAISERROR(N'La matrícula proporcionada no cumple con el formato institucional UV.', 1, 1);
    END;

    SELECT
        @corteEfectivo AS fechaCorteAplicada,
        e.matricula,
        CONCAT(pf.nombrePila, N' ', pf.apellidoP, ISNULL(N' ' + pf.apellidoM, N'')) AS nombreCompleto,
        pf.correo,
        e.semestre,
        c.regionEscolar AS campus,
        SUM(CASE WHEN s.idSancion IS NOT NULL THEN 1 ELSE 0 END) AS totalSanciones,
        SUM(CASE WHEN s.estadoSancion = N'Pendiente' THEN 1 ELSE 0 END) AS sancionesPendientes,
        SUM(CASE WHEN s.estadoSancion = N'Pagada'    THEN 1 ELSE 0 END) AS sancionesPagadas,
        SUM(CASE WHEN s.estadoSancion = N'Condonada' THEN 1 ELSE 0 END) AS sancionesCondonadas,
        CAST(ROUND(SUM(CASE WHEN s.estadoSancion = N'Pendiente' THEN s.monto ELSE 0.0 END), 2) AS DECIMAL(10, 2)) AS saldoPendiente,
        CAST(ROUND(SUM(CASE WHEN s.estadoSancion = N'Pagada'    THEN s.monto ELSE 0.0 END), 2) AS DECIMAL(10, 2)) AS montoPagado,
        CAST(ROUND(SUM(CASE WHEN s.estadoSancion = N'Condonada' THEN s.monto ELSE 0.0 END), 2) AS DECIMAL(10, 2)) AS montoCondonado,
        MAX(CASE WHEN s.estadoSancion = N'Pendiente' AND s.bloqueoSistema = 1 THEN 1 ELSE 0 END) AS bloqueoActivo,
        CASE
            WHEN SUM(CASE WHEN s.estadoSancion = N'Pendiente' THEN s.monto ELSE 0.0 END) > 0
                THEN N'Con adeudo pendiente'
            WHEN SUM(CASE WHEN s.idSancion IS NOT NULL THEN 1 ELSE 0 END) > 0
                THEN N'Sin adeudo (sanciones pagadas/condonadas)'
            ELSE N'Sin sanciones registradas'
        END AS estadoCuenta
    FROM dbo.Estudiantes e
    INNER JOIN dbo.PersonasFei pf ON e.idPersona_FK = pf.idPersona
    INNER JOIN dbo.Campus c ON pf.idCampus_FK = c.idCampus
    LEFT JOIN dbo.Prestamos p
        ON e.matricula = p.matricula_FK
    LEFT JOIN dbo.Sanciones s
        ON p.idPrestamo = s.idPrestamo_FK
        AND s.fechaSancion <= @corteEfectivo
    WHERE (@matricula IS NULL OR e.matricula = @matricula)
    GROUP BY
        e.matricula,
        pf.nombrePila,
        pf.apellidoP,
        pf.apellidoM,
        pf.correo,
        e.semestre,
        c.regionEscolar
    HAVING (@soloConAdeudo = 0 OR SUM(CASE WHEN s.estadoSancion = N'Pendiente' THEN s.monto ELSE 0.0 END) > 0)
    ORDER BY saldoPendiente DESC, montoPagado DESC, e.matricula ASC;
END;
GO