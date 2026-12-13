from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Integer,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    func,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 13.1. Notificaciones
class Notificacion(Base):
    __tablename__ = "notificaciones"

    __table_args__ = (
        CheckConstraint(
            "leido_en >= creado_en",
            name="fecha_lectura_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=False,
    )

    emisor_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=True,
    )

    cita_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("citas.id"),
        nullable=True,
    )

    tt_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("trabajos_terminales.id"),
        nullable=True,
    )

    amistad_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("amistades.id"),
        nullable=True,
    )

    equipo_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("equipos.id"),
        nullable=True,
    )

    clase_virtual_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("clases_virtuales.id"),
        nullable=True,
    )

    material_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("materiales.id"),
        nullable=True,
    )

    tipo: Mapped[str] = mapped_column(
        String(40), nullable=False
    )

    titulo: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    mensaje: Mapped[str] = mapped_column(
        Text, nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    leido_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 13.2. Dispositivos
class Dispositivo(Base):
    __tablename__ = "dispositivos"

    __table_args__ = (
        ForeignKeyConstraint(
            ["sesion_id", "usuario_id"],
            ["sesiones.id", "sesiones.usuario_id"],
            name="fk_dispositivos_sesion_usuario",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=False,
    )

    sesion_id: Mapped[UUID] = mapped_column(
        Uuid, nullable=False
    )

    token_fcm: Mapped[str] = mapped_column(
        Text, nullable=False, unique=True
    )

    plataforma: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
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


# 13.3. Preferencias de notificacion
class PreferenciaNotificacion(Base):
    __tablename__ = "preferencias_notificacion"

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        primary_key=True,
    )

    notificaciones_push: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    recordatorios_citas: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    avisos_amistad: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    avisos_equipos: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    avisos_tt: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    avisos_academicos: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    actualizado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


# 13.4. Recordatorios
class Recordatorio(Base):
    __tablename__ = "recordatorios"

    __table_args__ = (
        UniqueConstraint(
            "cita_id",
            "usuario_id",
            "anticipacion_minutos",
            name="uq_recordatorios_cita_usuario_anticipacion",
        ),
        ForeignKeyConstraint(
            ["cita_id", "usuario_id"],
            [
                "cita_participantes.cita_id",
                "cita_participantes.usuario_id",
            ],
            name="fk_recordatorios_cita_participante",
        ),
        CheckConstraint(
            "anticipacion_minutos > 0",
            name="anticipacion_positiva",
        ),
        CheckConstraint(
            "estado IN "
            "('pendiente', 'enviado', 'cancelado', 'fallido')",
            name="estado_valido",
        ),
        CheckConstraint(
            "enviado_en >= creado_en",
            name="fecha_envio_valida",
        ),
        CheckConstraint(
            "estado <> 'enviado' OR enviado_en IS NOT NULL",
            name="envio_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    cita_id: Mapped[UUID] = mapped_column(
        Uuid, nullable=False
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid, nullable=False
    )

    anticipacion_minutos: Mapped[int] = mapped_column(
        Integer, nullable=False
    )

    programado_para: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    enviado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )