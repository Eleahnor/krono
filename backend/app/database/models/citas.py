from datetime import datetime, time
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
    Time,
    UniqueConstraint,
    Uuid,
    func,
    text,
    true,
)
from sqlalchemy.dialects.postgresql import ExcludeConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


# 8.1. Disponibilidad del profesor
class DisponibilidadProfesor(Base):
    __tablename__ = "disponibilidad_profesor"

    __table_args__ = (
        UniqueConstraint(
            "profesor_id",
            "periodo_id",
            name="uq_disponibilidad_profesor_periodo",
        ),
        CheckConstraint(
            "duracion_preferida_minutos > 0",
            name="duracion_positiva",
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

    periodo_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("periodos_escolares.id"),
        nullable=False,
    )

    acepta_citas: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    duracion_preferida_minutos: Mapped[int | None] = mapped_column(
        SmallInteger, nullable=True
    )

    actualizado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )


# 8.2. Franjas de disponibilidad
class FranjaDisponibilidad(Base):
    __tablename__ = "franjas_disponibilidad"

    __table_args__ = (
        CheckConstraint(
            "dia_semana BETWEEN 1 AND 5",
            name="dia_semana_valido",
        ),
        CheckConstraint(
            "hora_fin > hora_inicio",
            name="horario_valido",
        ),
        CheckConstraint(
            "modalidad IN ('presencial', 'virtual', 'ambas')",
            name="modalidad_valida",
        ),
        ExcludeConstraint(
            ("disponibilidad_id", "="),
            ("dia_semana", "="),
            (
                text(
                    "numrange("
                    "EXTRACT(EPOCH FROM hora_inicio), "
                    "EXTRACT(EPOCH FROM hora_fin), '[)')"
                ),
                "&&",
            ),
            where=text("activo = true"),
            using="gist",
            name="ex_franjas_disponibilidad_superpuestas",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    disponibilidad_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("disponibilidad_profesor.id"),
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

    modalidad: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    espacio_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("espacios.id"),
        nullable=True,
    )

    ubicacion_adicional: Mapped[str | None] = mapped_column(
        String(250), nullable=True
    )

    activo: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )


# 8.3. Excepciones de disponibilidad
class ExcepcionDisponibilidad(Base):
    __tablename__ = "excepciones_disponibilidad"

    __table_args__ = (
        CheckConstraint(
            "fin > inicio",
            name="intervalo_valido",
        ),
        CheckConstraint(
            "tipo IN ('bloqueo', 'disponibilidad_adicional')",
            name="tipo_valido",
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

    inicio: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    fin: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    tipo: Mapped[str] = mapped_column(
        String(30), nullable=False
    )

    motivo: Mapped[str | None] = mapped_column(
        String(250), nullable=True
    )

    creado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )


# 9.1. Citas
class Cita(Base):
    __tablename__ = "citas"

    __table_args__ = (
        UniqueConstraint(
            "id",
            "tt_id",
            name="uq_citas_id_tt",
        ),
        CheckConstraint(
            "fin > inicio",
            name="intervalo_valido",
        ),
        CheckConstraint(
            "modalidad IN ('presencial', 'virtual')",
            name="modalidad_valida",
        ),
        CheckConstraint(
            "estado IN ("
            "'pendiente', 'aceptada', 'rechazada', "
            "'cancelada', "
            "'pendiente_reagendacion_profesor', "
            "'pendiente_reagendacion_alumno', "
            "'finalizada'"
            ")",
            name="estado_valido",
        ),
        CheckConstraint(
            "num_nonnulls(grupo_materia_id, tt_id) = 1",
            name="contexto_academico_unico",
        ),
        CheckConstraint(
            "equipo_id IS NULL OR grupo_materia_id IS NOT NULL",
            name="equipo_contexto_academico",
        ),
        CheckConstraint(
            "estado <> 'cancelada' OR cancelado_por_id IS NOT NULL",
            name="cancelacion_valida",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    solicitante_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=False,
    )

    periodo_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("periodos_escolares.id"),
        nullable=False,
    )

    grupo_materia_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("grupo_materia.id"),
        nullable=True,
    )

    equipo_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("equipos.id"),
        nullable=True,
    )

    tt_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("trabajos_terminales.id"),
        nullable=True,
    )

    motivo: Mapped[str] = mapped_column(
        String(250), nullable=False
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

    modalidad: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    espacio_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("espacios.id"),
        nullable=True,
    )

    ubicacion_adicional: Mapped[str | None] = mapped_column(
        String(250), nullable=True
    )

    plataforma_virtual: Mapped[str | None] = mapped_column(
        String(30), nullable=True
    )

    enlace_virtual: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )

    estado: Mapped[str] = mapped_column(
        String(30), nullable=False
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

    cancelado_por_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=True,
    )

    motivo_cancelacion: Mapped[str | None] = mapped_column(
        Text, nullable=True
    )


# 9.2. Participantes de las citas
class CitaParticipante(Base):
    __tablename__ = "cita_participantes"

    __table_args__ = (
        CheckConstraint(
            "estado_confirmacion IN "
            "('pendiente', 'aceptado', 'rechazado')",
            name="confirmacion_valida",
        ),
        CheckConstraint(
            "respondido_en >= agregado_en",
            name="fecha_respuesta_valida",
        ),
    )

    cita_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("citas.id"),
        primary_key=True,
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        primary_key=True,
    )

    obligatorio: Mapped[bool] = mapped_column(
        Boolean, nullable=False, server_default=true()
    )

    estado_confirmacion: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    respondido_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

    agregado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )


# 9.3. Reagendaciones de citas
class CitaReagendacion(Base):
    __tablename__ = "cita_reagendaciones"

    __table_args__ = (
        CheckConstraint(
            "fin_anterior > inicio_anterior",
            name="intervalo_anterior_valido",
        ),
        CheckConstraint(
            "fin_propuesto > inicio_propuesto",
            name="intervalo_propuesto_valido",
        ),
        CheckConstraint(
            "estado IN "
            "('pendiente', 'aceptada', 'rechazada', 'cancelada')",
            name="estado_valido",
        ),
        CheckConstraint(
            "resuelto_en >= creado_en",
            name="fecha_resolucion_valida",
        ),
        Index(
            "uq_cita_reagendaciones_pendiente",
            "cita_id",
            unique=True,
            postgresql_where=text("estado = 'pendiente'"),
        ),
    )

    id: Mapped[UUID] = mapped_column(
        Uuid, primary_key=True, default=uuid4
    )

    cita_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("citas.id"),
        nullable=False,
    )

    propuesto_por_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        nullable=False,
    )

    inicio_anterior: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    fin_anterior: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    inicio_propuesto: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    fin_propuesto: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    motivo: Mapped[str | None] = mapped_column(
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

    resuelto_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 9.4. Respuestas de reagendaciones
class ReagendacionRespuesta(Base):
    __tablename__ = "reagendacion_respuestas"

    __table_args__ = (
        CheckConstraint(
            "estado IN ('pendiente', 'aceptada', 'rechazada')",
            name="estado_valido",
        ),
    )

    reagendacion_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("cita_reagendaciones.id"),
        primary_key=True,
    )

    usuario_id: Mapped[UUID] = mapped_column(
        Uuid,
        ForeignKey("usuarios.id"),
        primary_key=True,
    )

    estado: Mapped[str] = mapped_column(
        String(20), nullable=False
    )

    respondido_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )


# 9.5. Reservas de agenda del profesor
class ReservaAgendaProfesor(Base):
    __tablename__ = "reservas_agenda_profesor"

    __table_args__ = (
        CheckConstraint(
            "fin > inicio",
            name="intervalo_valido",
        ),
        CheckConstraint(
            "num_nonnulls("
            "cita_id, horario_clase_id, clase_virtual_id"
            ") = 1",
            name="origen_unico",
        ),
        ExcludeConstraint(
            ("profesor_id", "="),
            (text("tstzrange(inicio, fin, '[)')"), "&&"),
            where=text("liberado_en IS NULL"),
            using="gist",
            name="ex_reservas_agenda_profesor_superpuestas",
        ),
        Index(
            "uq_reservas_profesor_cita_activa",
            "profesor_id",
            "cita_id",
            unique=True,
            postgresql_where=text(
                "liberado_en IS NULL AND cita_id IS NOT NULL"
            ),
        ),
        Index(
            "uq_reservas_profesor_clase_virtual_activa",
            "profesor_id",
            "clase_virtual_id",
            unique=True,
            postgresql_where=text(
                "liberado_en IS NULL "
                "AND clase_virtual_id IS NOT NULL"
            ),
        ),
        Index(
            "uq_reservas_profesor_horario_ocurrencia",
            "profesor_id",
            "horario_clase_id",
            "inicio",
            unique=True,
            postgresql_where=text(
                "liberado_en IS NULL "
                "AND horario_clase_id IS NOT NULL"
            ),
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

    cita_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("citas.id"),
        nullable=True,
    )

    horario_clase_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("horarios_clase.id"),
        nullable=True,
    )

    clase_virtual_id: Mapped[UUID | None] = mapped_column(
        Uuid,
        ForeignKey("clases_virtuales.id"),
        nullable=True,
    )

    inicio: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    fin: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    liberado_en: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

