USE BibliotecaFEI;
GO

CREATE TABLE Campus (
    idCampus INT IDENTITY(1,1) NOT NULL,
    regionEscolar NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_Campus PRIMARY KEY (idCampus),
    CONSTRAINT UQ_Campus_regionEscolar UNIQUE (regionEscolar),
    CONSTRAINT CK_Campus_regionValida CHECK (LEN(regionEscolar) > 0)
);

CREATE TABLE PersonasFei (
    idPersona INT NOT NULL,
    correo NVARCHAR(100) NOT NULL,
    nombrePila NVARCHAR(60) NOT NULL,
    apellidoP NVARCHAR(60) NOT NULL,
    apellidoM NVARCHAR(60) NULL,
    fechaNacimiento DATE NULL,
    idCampus_FK INT NOT NULL,
    CONSTRAINT PK_PersonasFei PRIMARY KEY (idPersona),
    CONSTRAINT UQ_PersonasFei_correo UNIQUE (correo),
    CONSTRAINT FK_PersonasFei_Campus FOREIGN KEY (idCampus_FK) REFERENCES Campus(idCampus),
    CONSTRAINT CK_PersonasFei_correoFormato CHECK (correo LIKE '%_@__%.__%'),
    CONSTRAINT CK_PersonasFei_nombreValido CHECK (LEN(nombrePila) > 0 AND nombrePila NOT LIKE '%[0-9]%'),
    CONSTRAINT CK_PersonasFei_apellidoPValido CHECK (LEN(apellidoP) > 0 AND apellidoP NOT LIKE '%[0-9]%'),
    CONSTRAINT CK_PersonasFei_apellidoMValido CHECK (apellidoM IS NULL OR (LEN(apellidoM) > 0 AND apellidoM NOT LIKE '%[0-9]%')),
    CONSTRAINT CK_PersonasFei_fechaNacimiento CHECK (
        fechaNacimiento IS NULL OR
        (fechaNacimiento >= '1930-01-01' AND fechaNacimiento <= DATEADD(YEAR, -15, GETDATE()))
    )
);

CREATE TABLE Telefonos (
    idTelefono INT IDENTITY(1,1) NOT NULL,
    idPersona_FK INT NOT NULL,
    numeroCelular NVARCHAR(20) NOT NULL,
    CONSTRAINT PK_Telefonos PRIMARY KEY (idTelefono),
    CONSTRAINT FK_Telefonos_PersonasFei FOREIGN KEY (idPersona_FK) REFERENCES PersonasFei(idPersona),
    CONSTRAINT CK_Telefonos_formato CHECK (
        (LEN(numeroCelular) = 10 AND numeroCelular NOT LIKE '%[^0-9]%')
        OR
        (LEFT(numeroCelular, 1) = '+' AND LEN(numeroCelular) BETWEEN 11 AND 15 AND SUBSTRING(numeroCelular, 2, 20) NOT LIKE '%[^0-9]%')
    )
);

CREATE TABLE Estudiantes (
    matricula NVARCHAR(20) NOT NULL,
    semestre INT NULL,
    idPersona_FK INT NOT NULL,
    CONSTRAINT PK_Estudiantes PRIMARY KEY (matricula),
    CONSTRAINT UQ_Estudiantes_idPersona UNIQUE (idPersona_FK),
    CONSTRAINT FK_Estudiantes_PersonasFei FOREIGN KEY (idPersona_FK) REFERENCES PersonasFei(idPersona),
    CONSTRAINT CK_Estudiantes_matriculaUV CHECK (
        matricula LIKE '[Ss][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
    ),
    CONSTRAINT CK_Estudiantes_semestre CHECK (semestre IS NULL OR (semestre BETWEEN 1 AND 14))
);

CREATE TABLE Maestros (
    numPersonal NVARCHAR(20) NOT NULL,
    areaLaboral NVARCHAR(100) NULL,
    idPersona_FK INT NOT NULL,
    CONSTRAINT PK_Maestros PRIMARY KEY (numPersonal),
    CONSTRAINT UQ_Maestros_idPersona UNIQUE (idPersona_FK),
    CONSTRAINT FK_Maestros_PersonasFei FOREIGN KEY (idPersona_FK) REFERENCES PersonasFei(idPersona),
    CONSTRAINT CK_Maestros_numPersonal CHECK (
        LEN(numPersonal) BETWEEN 4 AND 10 AND
        numPersonal NOT LIKE '%[^0-9]%'
    ),
    CONSTRAINT CK_Maestros_areaLaboral CHECK (areaLaboral IS NULL OR LEN(areaLaboral) > 0)
);

CREATE TABLE Editoriales (
    idEditorial INT IDENTITY(1,1) NOT NULL,
    nombreEditorial NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_Editoriales PRIMARY KEY (idEditorial),
    CONSTRAINT UQ_Editoriales_nombre UNIQUE (nombreEditorial),
    CONSTRAINT CK_Editoriales_nombreValido CHECK (LEN(nombreEditorial) > 0)
);

CREATE TABLE Recursos (
    idRecurso INT NOT NULL,
    clasificacion NVARCHAR(50) NOT NULL,
    anio INT NULL,
    fechaPublicacion DATE NULL,
    titulo NVARCHAR(200) NOT NULL,
    edicion INT NULL,
    idEditorial_FK INT NOT NULL,
    CONSTRAINT PK_Recursos PRIMARY KEY (idRecurso),
    CONSTRAINT FK_Recursos_Editoriales FOREIGN KEY (idEditorial_FK) REFERENCES Editoriales(idEditorial),
    CONSTRAINT CK_Recursos_clasificacion CHECK (LEN(clasificacion) > 0),
    CONSTRAINT CK_Recursos_titulo CHECK (LEN(titulo) > 0),
    CONSTRAINT CK_Recursos_anio CHECK (anio IS NULL OR (anio BETWEEN 1950 AND 2026)),
    CONSTRAINT CK_Recursos_edicion CHECK (edicion IS NULL OR edicion >= 1)
);

CREATE TABLE Ejemplares (
    codigoBarras NVARCHAR(50) NOT NULL,
    idRecurso_FK INT NOT NULL,
    numeroCopia INT NOT NULL,
    precio FLOAT NULL,
    estadoEjemplar NVARCHAR(30) NOT NULL CONSTRAINT DF_Ejemplares_estado DEFAULT N'Disponible',
    ubicacion NVARCHAR(100) NULL,
    bibliotecaOrigen NVARCHAR(100) NOT NULL CONSTRAINT DF_Ejemplares_biblioteca DEFAULT N'Biblioteca FEI - Xalapa',
    CONSTRAINT PK_Ejemplares PRIMARY KEY (codigoBarras),
    CONSTRAINT FK_Ejemplares_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_Ejemplares_codigoBarras CHECK (LEN(codigoBarras) > 0),
    CONSTRAINT CK_Ejemplares_numeroCopia CHECK (numeroCopia >= 1),
    CONSTRAINT CK_Ejemplares_precio CHECK (precio IS NULL OR precio >= 0),
    CONSTRAINT CK_Ejemplares_estado CHECK (
        estadoEjemplar IN (N'Disponible', N'Prestado', N'Perdido', N'Reservado')
    ),
    CONSTRAINT CK_Ejemplares_biblioteca CHECK (LEN(bibliotecaOrigen) > 0)
);

CREATE TABLE Autores (
    idAutor INT NOT NULL,
    nombrePila NVARCHAR(60) NOT NULL,
    apellidoP NVARCHAR(60) NOT NULL,
    apellidoM NVARCHAR(60) NULL,
    CONSTRAINT PK_Autores PRIMARY KEY (idAutor),
    CONSTRAINT CK_Autores_nombreValido CHECK (LEN(nombrePila) > 0 AND nombrePila NOT LIKE '%[0-9]%'),
    CONSTRAINT CK_Autores_apellidoPValido CHECK (LEN(apellidoP) > 0 AND apellidoP NOT LIKE '%[0-9]%'),
    CONSTRAINT CK_Autores_apellidoMValido CHECK (apellidoM IS NULL OR (LEN(apellidoM) > 0 AND apellidoM NOT LIKE '%[0-9]%'))
);

CREATE TABLE RecursosAutores (
    idAutor_FK INT NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_RecursosAutores PRIMARY KEY (idAutor_FK, idRecurso_FK),
    CONSTRAINT FK_RecursosAutores_Autores FOREIGN KEY (idAutor_FK) REFERENCES Autores(idAutor),
    CONSTRAINT FK_RecursosAutores_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso)
);

CREATE TABLE Tesis (
    clasificacionTesis NVARCHAR(50) NOT NULL,
    grado NVARCHAR(50) NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_Tesis PRIMARY KEY (clasificacionTesis),
    CONSTRAINT UQ_Tesis_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_Tesis_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_Tesis_grado CHECK (grado IN (N'Licenciatura', N'Especialidad', N'Maestría', N'Doctorado'))
);

CREATE TABLE Videos (
    idClasificador NVARCHAR(50) NOT NULL,
    formato NVARCHAR(30) NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_Videos PRIMARY KEY (idClasificador),
    CONSTRAINT UQ_Videos_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_Videos_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_Videos_formato CHECK (formato IN (N'DVD', N'Blu-ray', N'MP4', N'VHS', N'Digital'))
);

CREATE TABLE RecursosElectronicos (
    idFolio NVARCHAR(50) NOT NULL,
    url NVARCHAR(255) NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_RecursosElectronicos PRIMARY KEY (idFolio),
    CONSTRAINT UQ_RecursosElectronicos_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_RecursosElectronicos_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_RecursosElectronicos_url CHECK (url LIKE N'http://%' OR url LIKE N'https://%')
);

CREATE TABLE MaterialesComplementarios (
    idFolio NVARCHAR(50) NOT NULL,
    url NVARCHAR(255) NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_MaterialesComplementarios PRIMARY KEY (idFolio),
    CONSTRAINT UQ_MaterialesComplementarios_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_MaterialesComplementarios_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_MaterialesComplementarios_url CHECK (url IS NULL OR url LIKE N'http://%' OR url LIKE N'https://%')
);

CREATE TABLE Libros (
    isbn NVARCHAR(20) NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_Libros PRIMARY KEY (isbn),
    CONSTRAINT UQ_Libros_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_Libros_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_Libros_isbn CHECK (LEN(REPLACE(isbn, '-', '')) IN (10, 13))
);

CREATE TABLE LibrosLiteratura (
    isbn NVARCHAR(20) NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_LibrosLiteratura PRIMARY KEY (isbn),
    CONSTRAINT UQ_LibrosLiteratura_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_LibrosLiteratura_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_LibrosLiteratura_isbn CHECK (LEN(REPLACE(isbn, '-', '')) IN (10, 13))
);

CREATE TABLE LibrosReferencia (
    isbn NVARCHAR(20) NOT NULL,
    idRecurso_FK INT NOT NULL,
    CONSTRAINT PK_LibrosReferencia PRIMARY KEY (isbn),
    CONSTRAINT UQ_LibrosReferencia_idRecurso UNIQUE (idRecurso_FK),
    CONSTRAINT FK_LibrosReferencia_Recursos FOREIGN KEY (idRecurso_FK) REFERENCES Recursos(idRecurso),
    CONSTRAINT CK_LibrosReferencia_isbn CHECK (LEN(REPLACE(isbn, '-', '')) IN (10, 13))
);

CREATE TABLE Prestamos (
    idPrestamo INT IDENTITY(1,1) NOT NULL,
    numPersonal_FK NVARCHAR(20) NULL,
    matricula_FK NVARCHAR(20) NULL,
    estadoPrestamo NVARCHAR(30) NOT NULL CONSTRAINT DF_Prestamos_estado DEFAULT N'Activo',
    numeroRenovaciones INT NOT NULL CONSTRAINT DF_Prestamos_renovaciones DEFAULT 0,
    CONSTRAINT PK_Prestamos PRIMARY KEY (idPrestamo),
    CONSTRAINT FK_Prestamos_Maestros FOREIGN KEY (numPersonal_FK) REFERENCES Maestros(numPersonal),
    CONSTRAINT FK_Prestamos_Estudiantes FOREIGN KEY (matricula_FK) REFERENCES Estudiantes(matricula),
    CONSTRAINT CK_Prestamos_usuarioExclusivo CHECK (
        (matricula_FK IS NOT NULL AND numPersonal_FK IS NULL) OR
        (matricula_FK IS NULL AND numPersonal_FK IS NOT NULL)
    ),
    CONSTRAINT CK_Prestamos_estado CHECK (estadoPrestamo IN (N'Activo', N'Devuelto', N'Renovado')),
    CONSTRAINT CK_Prestamos_renovaciones CHECK (numeroRenovaciones IN (0, 1))
);

CREATE TABLE DetallesPrestamos (
    idPrestamo_FK INT NOT NULL,
    codigoBarras_FK NVARCHAR(50) NOT NULL,
    fechaPrestamo DATE NOT NULL,
    fechaDevolucionEsperada DATE NOT NULL,
    fechaDevolucionReal DATE NULL,
    CONSTRAINT PK_DetallesPrestamos PRIMARY KEY (idPrestamo_FK, codigoBarras_FK),
    CONSTRAINT UQ_DetallesPrestamos_Activo UNIQUE (codigoBarras_FK, fechaDevolucionReal),
    CONSTRAINT FK_DetallesPrestamos_Prestamos FOREIGN KEY (idPrestamo_FK) REFERENCES Prestamos(idPrestamo),
    CONSTRAINT FK_DetallesPrestamos_Ejemplares FOREIGN KEY (codigoBarras_FK) REFERENCES Ejemplares(codigoBarras),
    CONSTRAINT CK_DetallesPrestamos_fechasEsperadas CHECK (fechaDevolucionEsperada >= fechaPrestamo),
    CONSTRAINT CK_DetallesPrestamos_fechasReales CHECK (fechaDevolucionReal IS NULL OR fechaDevolucionReal >= fechaPrestamo)
);

CREATE TABLE Sanciones (
    idSancion INT IDENTITY(1,1) NOT NULL,
    idPrestamo_FK INT NOT NULL,
    tipoSancion NVARCHAR(50) NOT NULL,
    motivoSancion NVARCHAR(255) NOT NULL,
    fechaSancion DATE NOT NULL,
    fechaBloqueo DATE NULL,
    adeudoLimite FLOAT NULL CONSTRAINT DF_Sanciones_adeudoLimite DEFAULT 50.00,
    bloqueoSistema BIT NOT NULL CONSTRAINT DF_Sanciones_bloqueo DEFAULT 0,
    monto FLOAT NOT NULL,
    estadoSancion NVARCHAR(30) NOT NULL CONSTRAINT DF_Sanciones_estado DEFAULT N'Pendiente',
    CONSTRAINT PK_Sanciones PRIMARY KEY (idSancion),
    CONSTRAINT FK_Sanciones_Prestamos FOREIGN KEY (idPrestamo_FK) REFERENCES Prestamos(idPrestamo),
    CONSTRAINT CK_Sanciones_tipo CHECK (
        tipoSancion IN (N'Multa por retraso', N'Suspensión por daño')
    ),
    CONSTRAINT CK_Sanciones_motivo CHECK (LEN(motivoSancion) > 0),
    CONSTRAINT CK_Sanciones_monto CHECK (monto >= 0),
    CONSTRAINT CK_Sanciones_adeudoLimite CHECK (adeudoLimite IS NULL OR adeudoLimite > 0),
    CONSTRAINT CK_Sanciones_estado CHECK (estadoSancion IN (N'Pendiente', N'Pagada', N'Condonada')),
    CONSTRAINT CK_Sanciones_fechaBloqueo CHECK (fechaBloqueo IS NULL OR fechaBloqueo >= fechaSancion),
    CONSTRAINT CK_Sanciones_consistenciaBloqueo CHECK (
        (bloqueoSistema = 0 AND fechaBloqueo IS NULL) OR
        (bloqueoSistema = 1 AND fechaBloqueo IS NOT NULL)
    )
);
GO