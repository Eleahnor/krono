from datetime import date, datetime, time
from uuid import UUID, uuid4

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Integer,
    SmallInteger,
    String,
    Text,
    Time,
    UniqueConstraint,
    Uuid,
    false,
    func,
    text,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 6.1. Periodos escolares
class PeriodoEscolar(Base):
    __tablename__ = "periodos_escolares"

    __table_args__ = (
        CheckConstraint(
            "fecha_fin > fecha_inicio",
            name="fechas_validas",
        ),
        CheckConstraint(
            "estado IN ('programado', 'vigente', 'finalizado')",
            name="estado_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    codigo: Mapped[str] = mapped_column(
        String(10), nullable=False, unique=True
    )

    fecha_inicio: Mapped[date] = mapped_column(
        Date, nullable=False
    )

    fecha_fin: Mapped[date] = mapped_column(
        Date, nullable=False
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )


# 6.2. Edificios
class Edificio(Base):
    __tablename__ = "edificios"

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    codigo: Mapped[str] = mapped_column(
        String(20), nullable=False, unique=True
    )

    nombre: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 6.3. Espacios
class Espacio(Base):
    __tablename__ = "espacios"

    __table_args__ = (
        CheckConstraint(
            "tipo IN ("
            "'salon', 'laboratorio', 'cubiculo', "
            "'oficina', 'auditorio', "
            "'punto_encuentro', 'otro'"
            ")",
            name="tipo_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    edificio_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("edificios.id"),
        nullable=True,
    )

    codigo: Mapped[str] = mapped_column(
        String(30), nullable=False, unique=True
    )

    nombre: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    piso: Mapped[int | None] = mapped_column(
        SmallInteger, nullable=True
    )

    tipo: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 6.4. Grupos
class Grupo(Base):
    __tablename__ = "grupos"

    __table_args__ = (
        UniqueConstraint(
            "periodo_id",
            "carrera_id",
            "codigo",
            name="uq_grupos_periodo_carrera_codigo",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    periodo_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("periodos_escolares.id"),
        nullable=False,
    )

    carrera_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("carreras.id"),
        nullable=False,
    )

    codigo: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    turno: Mapped[str | None] = mapped_column(
        String(20), nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 6.5. Docentes pendientes de vinculacion
class DocentePendienteVinculacion(Base):
    __tablename__ = "docentes_pendientes_vinculacion"

    __table_args__ = (
        CheckConstraint(
            "estado IN ('pendiente', 'vinculado', 'descartado')",
            name="estado_valido",
        ),
        CheckConstraint(
            "estado <> 'vinculado' OR "
            "(profesor_id IS NOT NULL "
            "AND vinculado_en IS NOT NULL)",
            name="vinculacion_valida",
        ),
        CheckConstraint(
            "vinculado_en >= creado_en",
            name="fecha_vinculacion_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    nombre_reportado: Mapped[str] = mapped_column(
        String(250), nullable=False
    )

    profesor_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        nullable=True,
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    vinculado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 6.6. Materias impartidas por grupo
class GrupoMateria(Base):
    __tablename__ = "grupo_materia"

    __table_args__ = (
        UniqueConstraint(
            "grupo_id",
            "plan_materia_id",
            name="uq_grupo_materia_grupo_plan_materia",
        ),
        CheckConstraint(
            "num_nonnulls(profesor_id, docente_pendiente_id) = 1",
            name="referencia_docente_unica",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    grupo_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupos.id"),
        nullable=False,
    )

    plan_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("plan_materias.id"),
        nullable=False,
    )

    profesor_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        nullable=True,
    )

    docente_pendiente_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("docentes_pendientes_vinculacion.id"),
        nullable=True,
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 6.7. Inscripciones
class Inscripcion(Base):
    __tablename__ = "inscripciones"

    __table_args__ = (
        UniqueConstraint(
            "alumno_id",
            "grupo_materia_id",
            name="uq_inscripciones_alumno_grupo_materia",
        ),
        CheckConstraint(
            "estado IN ('pendiente', 'activa', 'baja', 'finalizada')",
            name="estado_valido",
        ),
        CheckConstraint(
            "origen IN ("
            "'saes_qr', 'saes_pdf', "
            "'lista_profesor', 'registro_autorizado'"
            ")",
            name="origen_valido",
        ),
        CheckConstraint(
            "verificado_en >= creado_en",
            name="fecha_verificacion_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    alumno_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    grupo_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupo_materia.id"),
        nullable=False,
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    origen: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    verificado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 6.8. Horarios de clase
class HorarioClase(Base):
    __tablename__ = "horarios_clase"

    __table_args__ = (
        UniqueConstraint(
            "id",
            "grupo_materia_id",
            name="uq_horarios_clase_id_grupo_materia",
        ),
        UniqueConstraint(
            "grupo_materia_id",
            "dia_semana",
            "hora_inicio",
            "hora_fin",
            name="uq_horarios_clase_sesion",
        ),
        CheckConstraint(
            "dia_semana BETWEEN 1 AND 7",
            name="dia_semana_valido",
        ),
        CheckConstraint(
            "hora_fin > hora_inicio",
            name="horario_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    grupo_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupo_materia.id"),
        nullable=False,
    )

    dia_semana: Mapped[int] = mapped_column(
        SmallInteger, nullable=False
    )

    hora_inicio: Mapped[time] = mapped_column(
        Time(timezone=False), nullable=False
    )

    hora_fin: Mapped[time] = mapped_column(
        Time(timezone=False), nullable=False
    )

    espacio_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("espacios.id"),
        nullable=True,
    )

    ubicacion_reportada: Mapped[str | None] = mapped_column(
        String(150), nullable=True
    )


# 7.1. Importaciones de horario
class ImportacionHorario(Base):
    __tablename__ = "importaciones_horario"

    __table_args__ = (
        CheckConstraint(
            "metodo IN ('qr_camara', 'qr_pdf', 'texto_pdf')",
            name="metodo_valido",
        ),
        CheckConstraint(
            "estado IN ("
            "'pendiente', 'procesando', 'completada', "
            "'revision_requerida', 'fallida'"
            ")",
            name="estado_valido",
        ),
        CheckConstraint(
            "materias_detectadas >= 0",
            name="materias_no_negativas",
        ),
        CheckConstraint(
            "inscripciones_procesadas >= 0",
            name="inscripciones_no_negativas",
        ),
        CheckConstraint(
            "finalizado_en >= creado_en",
            name="fecha_finalizacion_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    alumno_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    periodo_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("periodos_escolares.id"),
        nullable=True,
    )

    metodo: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    fuente_verificada: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
    )

    materias_detectadas: Mapped[int] = mapped_column(
        Integer, nullable=False, server_default=text("0")
    )

    inscripciones_procesadas: Mapped[int] = mapped_column(
        Integer, nullable=False, server_default=text("0")
    )

    detalle_resultado: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    finalizado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 7.2. Cargas de listas de alumnos
class CargaListaAlumnos(Base):
    __tablename__ = "cargas_listas_alumnos"

    __table_args__ = (
        UniqueConstraint(
            "id",
            "grupo_materia_id",
            name="uq_cargas_listas_id_grupo_materia",
        ),
        CheckConstraint(
            "estado IN ("
            "'pendiente', 'procesando', 'completada', "
            "'revision_requerida', 'fallida'"
            ")",
            name="estado_valido",
        ),
        CheckConstraint(
            "alumnos_detectados >= 0",
            name="detectados_no_negativos",
        ),
        CheckConstraint(
            "alumnos_vinculados >= 0",
            name="vinculados_no_negativos",
        ),
        CheckConstraint(
            "alumnos_vinculados <= alumnos_detectados",
            name="cantidad_vinculados_valida",
        ),
        CheckConstraint(
            "finalizado_en >= creado_en",
            name="fecha_finalizacion_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    profesor_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        nullable=False,
    )

    grupo_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupo_materia.id"),
        nullable=False,
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    alumnos_detectados: Mapped[int] = mapped_column(
        Integer, nullable=False, server_default=text("0")
    )

    alumnos_vinculados: Mapped[int] = mapped_column(
        Integer, nullable=False, server_default=text("0")
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    finalizado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 7.3. Alumnos pendientes de vinculacion
class AlumnoPendienteVinculacion(Base):
    __tablename__ = "alumnos_pendientes_vinculacion"

    __table_args__ = (
        UniqueConstraint(
            "grupo_materia_id",
            "boleta",
            name="uq_alumnos_pendientes_grupo_boleta",
        ),
        ForeignKeyConstraint(
            ["carga_id", "grupo_materia_id"],
            [
                "cargas_listas_alumnos.id",
                "cargas_listas_alumnos.grupo_materia_id",
            ],
            name="fk_alumnos_pendientes_carga_grupo",
        ),
        CheckConstraint(
            "boleta ~ '^[0-9]{10}$'",
            name="boleta_formato",
        ),
        CheckConstraint(
            "(alumno_id IS NULL AND vinculado_en IS NULL) "
            "OR "
            "(alumno_id IS NOT NULL AND vinculado_en IS NOT NULL)",
            name="vinculacion_valida",
        ),
        CheckConstraint(
            "vinculado_en >= creado_en",
            name="fecha_vinculacion_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    carga_id: Mapped[UUID] = mapped_column(
        Uuid, nullable=False
    )

    grupo_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupo_materia.id"),
        nullable=False,
    )

    boleta: Mapped[str] = mapped_column(
        String(10), nullable=False
    )

    alumno_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=True,
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    vinculado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

