from datetime import date, datetime
from uuid import UUID, uuid4

from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    func,
    text,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 14.1. Clases virtuales
class ClaseVirtual(Base):
    __tablename__ = "clases_virtuales"

    __table_args__ = (
        UniqueConstraint(
            "id",
            "grupo_materia_id",
            name="uq_clases_virtuales_id_grupo_materia",
        ),
        ForeignKeyConstraint(
            ["horario_clase_id", "grupo_materia_id"],
            [
                "horarios_clase.id",
                "horarios_clase.grupo_materia_id",
            ],
            name="fk_clases_virtuales_horario_grupo",
        ),
        CheckConstraint(
            "fin > inicio",
            name="intervalo_valido",
        ),
        CheckConstraint(
            "estado IN "
            "('programada', 'cancelada', 'finalizada')",
            name="estado_valido",
        ),
        CheckConstraint(
            "(horario_clase_id IS NULL "
            "AND fecha_sesion_original IS NULL) "
            "OR "
            "(horario_clase_id IS NOT NULL "
            "AND fecha_sesion_original IS NOT NULL)",
            name="sustitucion_valida",
        ),
        CheckConstraint(
            "enlace_virtual IS NULL "
            "OR enlace_virtual ~* '^https://[^[:space:]]+$'",
            name="enlace_https",
        ),
        Index(
            "uq_clases_virtuales_sesion_original",
            "horario_clase_id",
            "fecha_sesion_original",
            unique=True,
            postgresql_where=text(
                "estado <> 'cancelada'"
            ),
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

    profesor_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        nullable=False,
    )

    horario_clase_id: Mapped[UUID | None] = mapped_column(
        Uuid, nullable=True
    )

    fecha_sesion_original: Mapped[date | None] = mapped_column(
        Date, nullable=True
    )

    titulo: Mapped[str] = mapped_column(
        String(200), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    inicio: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    fin: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    plataforma: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    enlace_virtual: Mapped[str | None] = mapped_column(
        Text, nullable=True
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


# 14.2. Materiales academicos
class Material(Base):
    __tablename__ = "materiales"

    __table_args__ = (
        ForeignKeyConstraint(
            ["clase_virtual_id", "grupo_materia_id"],
            [
                "clases_virtuales.id",
                "clases_virtuales.grupo_materia_id",
            ],
            name="fk_materiales_clase_virtual_grupo",
        ),
        CheckConstraint(
            "tipo IN ('archivo', 'enlace')",
            name="tipo_valido",
        ),
        CheckConstraint(
            "("
            "tipo = 'archivo' "
            "AND clave_almacenamiento IS NOT NULL "
            "AND nombre_archivo IS NOT NULL "
            "AND tamanio_bytes IS NOT NULL "
            "AND tamanio_bytes > 0 "
            "AND url_externa IS NULL"
            ") OR ("
            "tipo = 'enlace' "
            "AND url_externa IS NOT NULL "
            "AND clave_almacenamiento IS NULL "
            "AND nombre_archivo IS NULL "
            "AND tipo_mime IS NULL "
            "AND tamanio_bytes IS NULL"
            ")",
            name="fuente_valida",
        ),
        CheckConstraint(
            "url_externa IS NULL "
            "OR url_externa ~* '^https://[^[:space:]]+$'",
            name="url_https",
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

    clase_virtual_id: Mapped[UUID | None] = mapped_column(
        Uuid, nullable=True
    )

    publicado_por_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("profesores.usuario_id"),
        nullable=False,
    )

    titulo: Mapped[str] = mapped_column(
        String(200), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    tipo: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    nombre_archivo: Mapped[str | None] = mapped_column(
        String(255), nullable=True
    )

    clave_almacenamiento: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    url_externa: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    tipo_mime: Mapped[str | None] = mapped_column(
        String(100), nullable=True
    )

    tamanio_bytes: Mapped[int | None] = mapped_column(
        BigInteger, nullable=True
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