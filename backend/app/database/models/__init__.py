"""Modelos de base de datos de Krono."""

from app.database.models.curricular import (
    Carrera,
    PlanEstudio,
    Materia,
    PlanMateria,
    TrayectoriaOptativa,
    TrayectoriaMateria,
    Seriacion,
)

from app.database.models.usuarios import (
    Usuario,
    Alumno,
    Profesor,
    Sesion,
    VerificacionInstitucional,
    TokenAccion,
)

from app.database.models.academico import (
    PeriodoEscolar,
    Edificio,
    Espacio,
    Grupo,
    DocentePendienteVinculacion,
    GrupoMateria,
    Inscripcion,
    HorarioClase,
    ImportacionHorario,
    CargaListaAlumnos,
    AlumnoPendienteVinculacion,
)

from app.database.models.citas import (
    DisponibilidadProfesor,
    FranjaDisponibilidad,
    ExcepcionDisponibilidad,
    Cita,
    CitaParticipante,
    CitaReagendacion,
    ReagendacionRespuesta,
    ReservaAgendaProfesor,
)

from app.database.models.social import (
    Amistad,
    CodigoAmistad,
    PermisoHorario,
    Equipo,
    EquipoIntegrante,
)

from app.database.models.trabajo_terminal import (
    TrabajoTerminal,
    TTIntegrante,
    TTProfesor,
    GrupoSeguimiento,
    GrupoSeguimientoProfesor,
    TTSeguimiento,
    Bitacora,
    AcuerdoTT,
    Asistencia,
)

from app.database.models.notificaciones import (
    Notificacion,
    Dispositivo,
    PreferenciaNotificacion,
    Recordatorio,
)

from app.database.models.recursos_academicos import (
    ClaseVirtual,
    Material,
)
