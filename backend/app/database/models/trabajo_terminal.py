from datetime import date, datetime
from uuid import UUID, uuid4

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    false,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 12.1. Trabajos terminales
class TrabajoTerminal(Base):
    __tablename__ = "trabajos_terminales"

    __table_args__ = (
        CheckConstraint(
            "estado IN "
            "('borrador', 'activo', 'finalizado', 'cancelado')",
            name="estado_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    numero_tt: Mapped[str] = mapped_column(
        String(30), nullable=False, unique=True
    )

    titulo: Mapped[str] = mapped_column(
        String(500), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    periodo_inicio_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("periodos_escolares.id"),
        nullable=False,
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    actualizado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


# 12.2. Integrantes del TT
class TTIntegrante(Base):
    __tablename__ = "tt_integrantes"

    __table_args__ = (
        CheckConstraint(
            "retirado_en >= incorporado_en",
            name="fecha_retiro_valida",
        ),
        Index(
            "uq_tt_integrantes_activos",
            "tt_id",
            "alumno_id",
            unique=True,
            postgresql_where=text(
                "retirado_en IS NULL"
            ),
        ),
        Index(
            "uq_tt_integrantes_lider_activo",
            "tt_id",
            unique=True,
            postgresql_where=text(
                "es_lider = true AND retirado_en IS NULL"
            ),
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    tt_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("trabajos_terminales.id"),
        nullable=False,
    )

    alumno_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    es_lider: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
    )

    incorporado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    retirado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 12.3. Profesores del TT
class TTProfesor(Base):
    __tablename__ = "tt_profesores"

    __table_args__ = (
        UniqueConstraint(
            "id",
            "tt_id",
            name="uq_tt_profesores_id_tt",
        ),
        CheckConstraint(
            "rol IN ('director', 'sinodal', 'seguimiento')",
            name="rol_valido",
        ),
        CheckConstraint(
            "retirado_en >= asignado_en",
            name="fecha_retiro_valida",
        ),
        Index(
            "uq_tt_profesores_activos",
            "tt_id",
            "profesor_id",
            unique=True,
            postgresql_where=text(
                "retirado_en IS NULL"
            ),
        ),
        Index(
            "uq_tt_profesores_seguimiento_activo",
            "tt_id",
            unique=True,
            postgresql_where=text(
                "rol = 'seguimiento' "
                "AND retirado_en IS NULL"
            ),
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    tt_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("trabajos_terminales.id"),
        nullable=False,
    )

    profesor_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        nullable=False,
    )

    rol: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    asignado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    retirado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 12.4. Grupos de seguimiento
class GrupoSeguimiento(Base):
    __tablename__ = "grupos_seguimiento"

    __table_args__ = (
        UniqueConstraint(
            "periodo_id",
            "codigo",
            "etapa",
            name="uq_grupos_seguimiento_periodo_codigo_etapa",
        ),
        CheckConstraint(
            "etapa IN (1, 2)",
            name="etapa_valida",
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

    codigo: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    etapa: Mapped[int] = mapped_column(
        SmallInteger, nullable=False
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
    )


# 12.5. Profesores de grupos de seguimiento
class GrupoSeguimientoProfesor(Base):
    __tablename__ = "grupo_seguimiento_profesores"

    grupo_seguimiento_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupos_seguimiento.id"),
        primary_key=True,
    )

    profesor_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        primary_key=True,
    )

    asignado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )


# 12.6. Seguimiento del TT
class TTSeguimiento(Base):
    __tablename__ = "tt_seguimiento"

    __table_args__ = (
        ForeignKeyConstraint(
            ["tt_profesor_id", "tt_id"],
            ["tt_profesores.id", "tt_profesores.tt_id"],
            name="fk_tt_seguimiento_profesor_tt",
        ),
        CheckConstraint(
            "finalizado_en >= asignado_en",
            name="fecha_finalizacion_valida",
        ),
        Index(
            "uq_tt_seguimiento_vigente",
            "tt_id",
            unique=True,
            postgresql_where=text(
                "finalizado_en IS NULL"
            ),
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    tt_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("trabajos_terminales.id"),
        nullable=False,
    )

    grupo_seguimiento_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupos_seguimiento.id"),
        nullable=False,
    )

    tt_profesor_id: Mapped[UUID] = mapped_column(
        Uuid, nullable=False
    )

    asignado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    finalizado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 12.7. Bitacoras de reuniones
class Bitacora(Base):
    __tablename__ = "bitacoras"

    __table_args__ = (
        ForeignKeyConstraint(
            ["cita_id", "tt_id"],
            ["citas.id", "citas.tt_id"],
            name="fk_bitacoras_cita_tt",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    tt_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("trabajos_terminales.id"),
        nullable=False,
    )

    cita_id: Mapped[UUID] = mapped_column(
        Uuid, nullable=False, unique=True
    )

    creado_por_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=False,
    )

    resumen: Mapped[str] = mapped_column(
        Text, nullable=False
    )

    observaciones: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    actualizado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


# 12.8. Acuerdos del TT
class AcuerdoTT(Base):
    __tablename__ = "acuerdos_tt"

    __table_args__ = (
        CheckConstraint(
            "estado IN ("
            "'pendiente', 'en_proceso', "
            "'completado', 'cancelado'"
            ")",
            name="estado_valido",
        ),
        CheckConstraint(
            "completado_en >= creado_en",
            name="fecha_cumplimiento_valida",
        ),
        CheckConstraint(
            "estado <> 'completado' "
            "OR completado_en IS NOT NULL",
            name="cumplimiento_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    bitacora_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("bitacoras.id"),
        nullable=False,
    )

    responsable_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=True,
    )

    descripcion: Mapped[str] = mapped_column(
        Text, nullable=False
    )

    fecha_limite: Mapped[date | None] = mapped_column(
        Date, nullable=True
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    completado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 12.9. Asistencias a reuniones
class Asistencia(Base):
    __tablename__ = "asistencias"

    __table_args__ = (
        ForeignKeyConstraint(
            ["cita_id", "usuario_id"],
            [
                "cita_participantes.cita_id",
                "cita_participantes.usuario_id",
            ],
            name="fk_asistencias_cita_participante",
        ),
        CheckConstraint(
            "estado IN ('presente', 'ausente', 'justificada')",
            name="estado_valido",
        ),
        CheckConstraint(
            "metodo IN ('manual', 'qr')",
            name="metodo_valido",
        ),
    )

    cita_id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    metodo: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    registrado_por_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=False,
    )

    registrado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )