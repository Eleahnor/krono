from decimal import Decimal
from uuid import UUID, uuid4

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    ForeignKey,
    Numeric,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    true,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 3.1. Carreras
class Carrera(Base):
    __tablename__ = "carreras"

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    clave: Mapped[str] = mapped_column(
        String(10), nullable=False, unique=True
    )

    nombre: Mapped[str] = mapped_column(
        String(150), nullable=False
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 3.2. Planes de estudio
class PlanEstudio(Base):
    __tablename__ = "planes_estudio"

    __table_args__ = (
        UniqueConstraint(
            "carrera_id",
            "anio",
            name="uq_planes_estudio_carrera_anio",
        ),
        CheckConstraint(
            "organizacion IN ('nivel', 'semestre')",
            name="organizacion_valida",
        ),
        CheckConstraint(
            "cantidad_etapas > 0",
            name="cantidad_etapas_positiva",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    carrera_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("carreras.id"),
        nullable=False,
    )

    anio: Mapped[int] = mapped_column(
        SmallInteger, nullable=False
    )

    organizacion: Mapped[str] = mapped_column(
        String(10), nullable=False
    )

    cantidad_etapas: Mapped[int] = mapped_column(
        SmallInteger, nullable=False
    )

    creditos_totales: Mapped[Decimal | None] = mapped_column(
        Numeric(6, 2), nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 3.3. Materias
class Materia(Base):
    __tablename__ = "materias"

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    nombre: Mapped[str] = mapped_column(
        String(250), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 3.4. Materias por plan de estudios
class PlanMateria(Base):
    __tablename__ = "plan_materias"

    __table_args__ = (
        UniqueConstraint(
            "plan_estudio_id",
            "clave_institucional",
            name="uq_plan_materias_plan_clave",
        ),
        UniqueConstraint(
            "plan_estudio_id",
            "materia_id",
            "etapa_curricular",
            name="uq_plan_materias_plan_materia_etapa",
        ),
        CheckConstraint(
            "etapa_curricular > 0",
            name="etapa_positiva",
        ),
        CheckConstraint(
            "creditos >= 0",
            name="creditos_no_negativos",
        ),
        CheckConstraint(
            "horas_teoria >= 0",
            name="horas_teoria_no_negativas",
        ),
        CheckConstraint(
            "horas_practica >= 0",
            name="horas_practica_no_negativas",
        ),
        CheckConstraint(
            "tipo IN ('obligatoria', 'optativa', 'electiva')",
            name="tipo_valido",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    plan_estudio_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("planes_estudio.id"),
        nullable=False,
    )

    materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("materias.id"),
        nullable=False,
    )

    clave_institucional: Mapped[str | None] = mapped_column(
        String(30), nullable=True
    )

    etapa_curricular: Mapped[int] = mapped_column(
        SmallInteger, nullable=False
    )

    creditos: Mapped[Decimal | None] = mapped_column(
        Numeric(6, 2), nullable=True
    )

    horas_teoria: Mapped[Decimal | None] = mapped_column(
        Numeric(5, 2), nullable=True
    )

    horas_practica: Mapped[Decimal | None] = mapped_column(
        Numeric(5, 2), nullable=True
    )

    tipo: Mapped[str] = mapped_column(
        String(20), nullable=False
    )


# 3.5. Trayectorias optativas
class TrayectoriaOptativa(Base):
    __tablename__ = "trayectorias_optativas"

    __table_args__ = (
        UniqueConstraint(
            "plan_estudio_id",
            "nombre",
            name="uq_trayectorias_optativas_plan_nombre",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    plan_estudio_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("planes_estudio.id"),
        nullable=False,
    )

    nombre: Mapped[str] = mapped_column(
        String(200), nullable=False
    )

    descripcion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )


# 3.6. Materias por trayectoria
class TrayectoriaMateria(Base):
    __tablename__ = "trayectoria_materias"

    trayectoria_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("trayectorias_optativas.id"),
        primary_key=True,
    )

    plan_materia_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("plan_materias.id"),
        primary_key=True,
    )

    orden: Mapped[int] = mapped_column(
        SmallInteger, nullable=False
    )


# 3.7. Seriaciones
class Seriacion(Base):
    __tablename__ = "seriaciones"

    __table_args__ = (
        CheckConstraint(
            "materia_previa_id <> materia_posterior_id",
            name="materias_diferentes",
        ),
    )

    materia_previa_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("plan_materias.id"),
        primary_key=True,
    )

    materia_posterior_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("plan_materias.id"),
        primary_key=True,
    )