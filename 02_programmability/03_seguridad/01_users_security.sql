USE BibliotecaFEI;
GO

/* Script: 01_users_security.sql
Objetivo: Roles y permisos de acceso a la base
Autor: Ingeniero de Calidad (QA) | Requerimientos/RN: REQ-12, REQ-13
Roles y permisos:
  usrBiblioteca (SELECT a todas las tablas, EXECUTE a procedimientos),
  usrAlumno (SELECT al catálogo, EXECUTE a sps_reporte_prestamos_usuario),
  usrDocente (SELECT al catálogo, EXECUTE a sps_reporte_prestamos_usuario)

Resultado: Crea los roles, un usuario de prueba por rol (bibliotecario01, alumno01, docente01) y muestra los permisos asignados
Validaciones, errores y permisos requeridos:
  Ningún rol tiene INSERT, UPDATE o DELETE directo en tablas.
  Usuarios sin login ni contraseña.
  Requiere ejecutarse como administrador (sa).
Prueba válida, frontera e inválida:
  - Válida: alumno01 consulta Recursos
  - Frontera: bibliotecario01 consulta PersonasFei pero no puede hacer INSERT directo en Campus
  - Inválida: alumno01 o docente01 hacen INSERT/UPDATE directo o ejecutan spi_prestamos (rechazado por permisos)
*/

-- 1. Limpieza (permite volver a correr el script)
IF USER_ID(N'bibliotecario01') IS NOT NULL DROP USER bibliotecario01;
IF USER_ID(N'alumno01')        IS NOT NULL DROP USER alumno01;
IF USER_ID(N'docente01')       IS NOT NULL DROP USER docente01;
IF DATABASE_PRINCIPAL_ID(N'usrBiblioteca') IS NOT NULL DROP ROLE usrBiblioteca;
IF DATABASE_PRINCIPAL_ID(N'usrAlumno')     IS NOT NULL DROP ROLE usrAlumno;
IF DATABASE_PRINCIPAL_ID(N'usrDocente')    IS NOT NULL DROP ROLE usrDocente;
GO

-- 2. Roles
CREATE ROLE usrBiblioteca;
CREATE ROLE usrAlumno;
CREATE ROLE usrDocente;
GO

-- 3. Usuarios de prueba (sin login ni contraseña) y su rol
CREATE USER bibliotecario01 WITHOUT LOGIN;
CREATE USER alumno01        WITHOUT LOGIN;
CREATE USER docente01       WITHOUT LOGIN;

ALTER ROLE usrBiblioteca 
ADD MEMBER bibliotecario01;

ALTER ROLE usrAlumno     
ADD MEMBER alumno01;

ALTER ROLE usrDocente    
ADD MEMBER docente01;
GO

-- 4. usrBiblioteca: lectura completa y ejecución de procedimientos
GRANT SELECT  ON SCHEMA::dbo TO usrBiblioteca;
GRANT EXECUTE ON SCHEMA::dbo TO usrBiblioteca;
GO

-- 5. usrAlumno y usrDocente: solo consulta del catálogo
GRANT SELECT ON dbo.Recursos                  TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.Ejemplares                TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.Editoriales               TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.Autores                   TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.RecursosAutores           TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.Libros                    TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.LibrosLiteratura          TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.LibrosReferencia          TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.Tesis                     TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.Videos                    TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.RecursosElectronicos      TO usrAlumno, usrDocente;
GRANT SELECT ON dbo.MaterialesComplementarios TO usrAlumno, usrDocente;
GO

-- 6. Datos personales y sanciones: no se consultan directo en la tabla
DENY SELECT ON dbo.PersonasFei TO usrAlumno, usrDocente;
DENY SELECT ON dbo.Telefonos   TO usrAlumno, usrDocente;
DENY SELECT ON dbo.Sanciones   TO usrAlumno, usrDocente;
GO

-- 7. Estado propio de préstamos y multas: por medio del reporte RPT-01.
--    Se asigna solo si el procedimiento ya existe; volver a correr este script cuando esté listo.
IF OBJECT_ID(N'dbo.sps_reporte_prestamos_usuario', N'P') IS NOT NULL
    EXEC (N'GRANT EXECUTE ON dbo.sps_reporte_prestamos_usuario TO usrAlumno, usrDocente;');
GO

-- 8. Verificación
SELECT r.name AS Rol, m.name AS Usuario
FROM sys.database_role_members rm
JOIN sys.database_principals r ON r.principal_id = rm.role_principal_id
JOIN sys.database_principals m ON m.principal_id = rm.member_principal_id
WHERE r.name IN (N'usrBiblioteca', N'usrAlumno', N'usrDocente')
ORDER BY r.name;

SELECT pr.name AS Rol,
       p.state_desc AS Estado,
       p.permission_name AS Permiso,
       CASE p.class WHEN 3 THEN N'SCHEMA::' + SCHEMA_NAME(p.major_id)
                    ELSE OBJECT_NAME(p.major_id) END AS Objeto
FROM sys.database_permissions p
JOIN sys.database_principals pr ON pr.principal_id = p.grantee_principal_id
WHERE pr.name IN (N'usrBiblioteca', N'usrAlumno', N'usrDocente')
ORDER BY pr.name, Objeto, Permiso;
GO
