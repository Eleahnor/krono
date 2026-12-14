from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    false,
    func,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 5.1. Usuarios
class Usuario(Base):
    __tablename__ = "usuarios"

    __table_args__ = (
        CheckConstraint(
            "rol IN ('alumno', 'profesor')",
            name="rol_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    nombre_completo: Mapped[str] = mapped_column(
        String(200), nullable=False
    )

    apodo: Mapped[str | None] = mapped_column(
        String(80), nullable=True
    )

    correo_institucional: Mapped[str] = mapped_column(
        String(254), nullable=False
    )

    password_hash: Mapped[str] = mapped_column(
        Text, nullable=False
    )

    telefono: Mapped[str | None] = mapped_column(
        String(20), nullable=True
    )

    foto_url: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    genero: Mapped[str | None] = mapped_column(
        String(30), nullable=True
    )

    rol: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    correo_verificado: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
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


# Unicidad del correo sin distinguir mayúsculas
Index(
    "uq_usuarios_correo_institucional_lower",
    func.lower(Usuario.correo_institucional),
    unique=True,
)


# 5.2. Alumnos
class Alumno(Base):
    __tablename__ = "alumnos"

    __table_args__ = (
        CheckConstraint(
            "boleta ~ '^[0-9]{10}$'",
            name="boleta_formato",
        ),
        CheckConstraint(
            "etapa_actual > 0",
            name="etapa_actual_positiva",
        ),
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        primary_key=True,
    )

    boleta: Mapped[str] = mapped_column(
        String(10), nullable=False, unique=True
    )

    plan_estudio_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("planes_estudio.id"),
        nullable=False,
    )

    etapa_actual: Mapped[int | None] = mapped_column(
        SmallInteger, nullable=True
    )

    turno: Mapped[str | None] = mapped_column(
        String(20), nullable=True
    )

    trabaja: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=false()
    )

    horario_laboral: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )


# 5.3. Profesores
class Profesor(Base):
    __tablename__ = "profesores"

    __table_args__ = (
        CheckConstraint(
            "numero_empleado ~ '^[A-Za-z0-9]{4,10}$'",
            name="numero_empleado_formato",
        ),
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        primary_key=True,
    )

    numero_empleado: Mapped[str] = mapped_column(
        String(10), nullable=False, unique=True
    )

    espacio_atencion_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("espacios.id"),
        nullable=True,
    )

    ubicacion_atencion: Mapped[str | None] = mapped_column(
        String(250), nullable=True
    )


# 5.4. Sesiones
class Sesion(Base):
    __tablename__ = "sesiones"

    __table_args__ = (
        UniqueConstraint(
            "id",
            "usuario_id",
            name="uq_sesiones_id_usuario",
        ),
        CheckConstraint(
            "expira_en > creado_en",
            name="expiracion_valida",
        ),
        CheckConstraint(
            "revocado_en >= creado_en",
            name="revocacion_valida",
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

    refresh_token_hash: Mapped[str] = mapped_column(
        Text, nullable=False, unique=True
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    expira_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    revocado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 5.5. Verificaciones institucionales
class VerificacionInstitucional(Base):
    __tablename__ = "verificaciones_institucionales"

    __table_args__ = (
        CheckConstraint(
            "tipo IN ("
            "'identidad_alumno', "
            "'inscripcion_escolar', "
            "'identidad_profesor'"
            ")",
            name="tipo_valido",
        ),
        CheckConstraint(
            "estado IN ("
            "'pendiente', "
            "'aprobada', "
            "'rechazada', "
            "'expirada'"
            ")",
            name="estado_valido",
        ),
        CheckConstraint(
            "tipo <> 'inscripcion_escolar' "
            "OR periodo_id IS NOT NULL",
            name="periodo_inscripcion_requerido",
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

    periodo_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("periodos_escolares.id"),
        nullable=True,
    )

    tipo: Mapped[str] = mapped_column(
        String(40), nullable=False
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    metodo: Mapped[str] = mapped_column(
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

    vigente_hasta: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 5.6. Tokens de acción
class TokenAccion(Base):
    __tablename__ = "tokens_accion"

    __table_args__ = (
        CheckConstraint(
            "tipo IN ("
            "'verificar_correo', "
            "'recuperar_password'"
            ")",
            name="tipo_valido",
        ),
        CheckConstraint(
            "expira_en > creado_en",
            name="expiracion_valida",
        ),
        CheckConstraint(
            "utilizado_en >= creado_en",
            name="utilizacion_valida",
        ),
        CheckConstraint(
            "revocado_en >= creado_en",
            name="revocacion_valida",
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

    token_hash: Mapped[str] = mapped_column(
        Text, nullable=False, unique=True
    )

    tipo: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )

    expira_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    utilizado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

    revocado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )