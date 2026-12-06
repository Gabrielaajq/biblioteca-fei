USE BibliotecaFEI;
GO

-- 1. Pruebas sps_reporte_prestamos_usuario
EXEC dbo.sps_reporte_prestamos_usuario; -- Todos los usuarios (incluye quienes tienen 0 préstamos)
EXEC dbo.sps_reporte_prestamos_usuario @tipoUsuario = N'Estudiante', @soloConPrestamos = 1;
EXEC dbo.sps_reporte_prestamos_usuario @identificador = N'S99999999', @soloConPrestamos = 0;
--EXEC dbo.sps_reporte_prestamos_usuario @tipoUsuario = N'Secretaria'; -- Inválido, arroja error 50000