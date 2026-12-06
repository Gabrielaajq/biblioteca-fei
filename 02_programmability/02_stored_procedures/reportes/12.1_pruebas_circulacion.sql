USE BibliotecaFEI;
GO

-- 2. Pruebas sps_reporte_circulacion
EXEC dbo.sps_reporte_circulacion; -- Todos los materiales (incluye quienes tienen 0 préstamos)
EXEC dbo.sps_reporte_circulacion @fechaInicio = '2026-01-01', @fechaFin = '2026-12-31';
EXEC dbo.sps_reporte_circulacion @fechaInicio = '2026-12-06', @fechaFin = '2026-12-06';
--EXEC dbo.sps_reporte_circulacion @fechaInicio = '2026-12-31', @fechaFin = '2026-01-01'; -- Inválido, arroja error 50000