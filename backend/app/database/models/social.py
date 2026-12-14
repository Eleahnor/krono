from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    false,
    func,
    text,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 10.1. Amistades
class Amistad(Base):
    __tablename__ = "amistades"

    __table_args__ = (
        CheckConstraint(
            "solicitante_id <> destinatario_id",
            name="usuarios_diferentes",
        ),
        CheckConstraint(
            "estado IN ("
            "'pendiente', 'aceptada', "
            "'rechazada', 'eliminada'"
            ")",
            name="estado_valido",
        ),
        CheckConstraint(
            "respondido_en >= creado_en",
            name="fecha_respuesta_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    solicitante_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    destinatario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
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

    respondido_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# Evitar amistades duplicadas en ambos sentidos
Index(
    "uq_amistades_par_alumnos",
    func.least(
        Amistad.solicitante_id,
        Amistad.destinatario_id,
    ),
    func.greatest(
        Amistad.solicitante_id,
        Amistad.destinatario_id,
    ),
    unique=True,
)


# 10.2. Codigos de amistad
class CodigoAmistad(Base):
    __tablename__ = "codigos_amistad"

    __table_args__ = (
        Index(
            "uq_codigos_amistad_alumno_activo",
            "alumno_id",
            unique=True,
            postgresql_where=text("activo = true"),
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

    codigo: Mapped[str] = mapped_column(
        String(20), nullable=False, unique=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )


# 10.3. Permisos para compartir horarios
class PermisoHorario(Base):
    __tablename__ = "permisos_horario"

    __table_args__ = (
        UniqueConstraint(
            "propietario_id",
            "destinatario_id",
            name="uq_permisos_horario_propietario_destinatario",
        ),
        CheckConstraint(
            "propietario_id <> destinatario_id",
            name="usuarios_diferentes",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    propietario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    destinatario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    compartir_clases: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
    )

    compartir_disponibilidad: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
    )

    actualizado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


# 11.1. Equipos academicos
class Equipo(Base):
    __tablename__ = "equipos"

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    grupo_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("grupo_materia.id"),
        nullable=False,
    )

    nombre: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    lider_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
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


# 11.2. Integrantes de equipos
class EquipoIntegrante(Base):
    __tablename__ = "equipo_integrantes"

    __table_args__ = (
        CheckConstraint(
            "retirado_en >= incorporado_en",
            name="fecha_retiro_valida",
        ),
        Index(
            "uq_equipo_integrantes_activos",
            "equipo_id",
            "alumno_id",
            unique=True,
            postgresql_where=text(
                "retirado_en IS NULL"
            ),
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    equipo_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("equipos.id"),
        nullable=False,
    )

    alumno_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("alumnos.usuario_id"),
        nullable=False,
    )

    incorporado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    retirado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )