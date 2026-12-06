USE BibliotecaFEI;
GO

-- 3. Pruebas sps_reporte_adeudos_alumno
EXEC dbo.sps_reporte_adeudos_alumnos; -- Todos los alumnos (incluye quienes tienen 0 adeudos)
EXEC dbo.sps_reporte_adeudos_alumnos @soloConAdeudo = 1;
EXEC dbo.sps_reporte_adeudos_alumnos @soloConAdeudo = 0;
EXEC dbo.sps_reporte_adeudos_alumnos @soloConAdeudo = abc; -- Inválido, arroja error 50000