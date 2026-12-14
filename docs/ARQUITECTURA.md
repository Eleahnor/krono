# Arquitectura de ESCOMeet

<p align="center"><img src="../assets/branding/escomeet_logo.png" width="120" alt="Logotipo de ESCOMeet"></p>

Diagramas en [Mermaid](https://mermaid.js.org): GitHub y VS Code (extensión
*Markdown Preview Mermaid Support*) los dibujan directamente. Sirven como base
para los diagramas UML que pide la rúbrica (casos de uso, clases, secuencia de
cita y ER).

## 1. Capas MVVM

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','primaryColor':'#E6EAFF','primaryBorderColor':'#2F2FE4','lineColor':'#5B5FD9','primaryTextColor':'#14247A'}}}%%
flowchart TB
  subgraph V["🖥️ View · features/*/views"]
    direction LR
    LoginView --- InicioView --- CitasView --- HorarioView --- PerfilView
  end
  subgraph VM["🧠 ViewModel · Riverpod Notifier / AsyncNotifier"]
    direction LR
    SesionViewModel --- CitasViewModel --- HorarioViewModel --- TTViewModel
  end
  subgraph D["📐 Model · domain/"]
    direction LR
    Modelos["Modelos<br/>Usuario · Cita · Grupo · TT"] --- Reglas["Reglas puras<br/>ReglasCita · ReglasTT"] --- Contratos["Contratos<br/>Repositorio&lt;T&gt; · CitaRepository"]
  end
  subgraph R["🗄️ Repository · data/repositories"]
    direction LR
    Repo["RepositorioOfflineFirst&lt;T&gt;"] --- CitaRepo["CitaRepositoryImpl<br/>(atómico)"] --- Auth["Auth Local / Supabase"]
  end
  subgraph DS["Fuentes de datos"]
    direction LR
    SQLite[("📱 SQLite<br/>caché offline")] --- Supa[("☁️ Supabase<br/>PostgreSQL + RLS")] --- Seguro[("🔐 Secure Storage<br/>JWT")]
  end
  V -- "ref.watch / ref.read" --> VM
  VM -- "usa reglas" --> D
  VM -- "llama" --> R
  R -- "implementa" --> Contratos
  R --> DS
  Sync["🔄 SyncService<br/>reconexión + Realtime"] --> SQLite
  Sync --> Supa

  classDef vista fill:#E6EAFF,stroke:#2F2FE4,color:#14247A
  classDef vm fill:#DFF6FB,stroke:#3FB2D8,color:#0B4A5E
  classDef dom fill:#FFF4D6,stroke:#C98A00,color:#5A3E00
  classDef rep fill:#E7F8EF,stroke:#0E9F6E,color:#0B4D36
  classDef ds fill:#F3E8FF,stroke:#7C3AED,color:#3B0A75
  class LoginView,InicioView,CitasView,HorarioView,PerfilView vista
  class SesionViewModel,CitasViewModel,HorarioViewModel,TTViewModel vm
  class Modelos,Reglas,Contratos dom
  class Repo,CitaRepo,Auth rep
  class SQLite,Supa,Seguro,Sync ds
```

Regla de dependencia (sesión F21): `domain/` no importa Flutter ni paquetes de
infraestructura; las vistas nunca hablan con SQLite o Supabase directamente.

## 2. Casos de uso por rol (RF-06)

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','lineColor':'#5B5FD9'}}}%%
flowchart LR
  A(["🎓 Alumno"]):::actor
  P(["👩‍🏫 Profesor"]):::actor
  X(["🤝 Director externo"]):::actor
  C(["📋 CATT"]):::actor
  M(["🏫 Moderador"]):::actor

  subgraph Sistema["ESCOMeet"]
    UC1([Registrarse e iniciar sesión])
    UC2([Capturar horario])
    UC3([Buscar profesor])
    UC4([Solicitar cita])
    UC5([Responder / reagendar cita])
    UC6([Registrar franjas y anticipación])
    UC7([Convocar a un grupo])
    UC8([Generar QR de asistencia])
    UC9([Escanear QR y responder encuesta])
    UC10([Gestionar TT])
    UC11([Importar TT por CSV])
    UC12([Corregir salones y croquis])
    UC13([Agregar amigos y ver su horario])
  end

  A --> UC1 & UC2 & UC3 & UC4 & UC5 & UC9 & UC13
  P --> UC1 & UC2 & UC5 & UC6 & UC7 & UC8 & UC10
  X --> UC1 & UC5 & UC6 & UC8
  C --> UC1 & UC10 & UC11 & UC3
  M --> UC1 & UC12

  classDef actor fill:#2F2FE4,stroke:#14247A,color:#FFFFFF
  style Sistema fill:#F7F8FF,stroke:#B9C0FF
```

## 3. Ciclo de vida de una cita (RF-20, RN-09)

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','primaryColor':'#E6EAFF','primaryBorderColor':'#2F2FE4','lineColor':'#5B5FD9'}}}%%
stateDiagram-v2
  direction LR
  [*] --> Pendiente: alumno solicita<br/>(franja libre, anticipación, ≤ 180 días)
  [*] --> Aceptada: profesor convoca a su grupo
  Pendiente --> Aceptada: profesor acepta
  Pendiente --> Rechazada: profesor rechaza<br/>(± contrapropuesta)
  Pendiente --> Cancelada: alumno retira
  Rechazada --> Aceptada: alumno acepta<br/>contrapropuesta
  Rechazada --> Cancelada: alumno declina
  Aceptada --> Reagendada: una parte propone<br/>otro horario
  Reagendada --> Aceptada: la otra parte<br/>acepta o rechaza
  Aceptada --> Cancelada: cancelar<br/>(con anticipación)<br/>o "no se realizó"
  Aceptada --> Finalizada: profesor y alumno<br/>responden la encuesta
  Cancelada --> [*]
  Finalizada --> [*]

  classDef pendiente fill:#FFF4D6,stroke:#8A5A00,color:#5A3E00
  classDef aceptada fill:#E7F8EF,stroke:#1B7F3B,color:#0B4D36
  classDef rechazada fill:#FDE8E7,stroke:#B3261E,color:#601410
  classDef reagendada fill:#EFE9FF,stroke:#5B3FC4,color:#2E1A73
  classDef cancelada fill:#EEEFF1,stroke:#5F6368,color:#303134
  classDef finalizada fill:#E1F4FB,stroke:#00658A,color:#00344A
  class Pendiente pendiente
  class Aceptada aceptada
  class Rechazada rechazada
  class Reagendada reagendada
  class Cancelada cancelada
  class Finalizada finalizada
```

## 4. Secuencia: solicitar una cita (RF-17, RNF-09)

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','actorBkg':'#2F2FE4','actorTextColor':'#FFFFFF','actorBorder':'#14247A','signalColor':'#5B5FD9','noteBkgColor':'#FFF4D6','noteBorderColor':'#C98A00','activationBkgColor':'#DFF6FB'}}}%%
sequenceDiagram
  autonumber
  actor A as 🎓 Alumno
  participant V as SolicitarCitaView
  participant VM as CitasViewModel
  participant R as ReglasCita
  participant Repo as CitaRepository
  participant S as Supabase (PostgreSQL)
  participant N as Notificaciones
  actor P as 👩‍🏫 Profesor

  A->>V: Elige profesor y propósito
  V->>VM: huecos(profesor)
  VM->>Repo: ocupadosDe(profesor)
  Repo->>S: rpc ocupados_de_profesor()
  S-->>Repo: intervalos ocupados (sin datos ajenos)
  VM->>R: huecosDisponibles(franjas, ocupados, anticipación)
  R-->>V: huecos de 30 min
  A->>V: Elige hueco y envía
  V->>VM: solicitar(SolicitudCita)
  VM->>R: validarHorario() · contextoPara()
  VM->>Repo: crear(cita)
  Repo->>S: insert citas
  alt Franja libre
    S-->>Repo: OK
    VM->>N: notificar al profesor
    N-->>P: "Nueva solicitud de cita"
    V-->>A: ✅ Solicitud enviada
  else Otro alumno la reservó primero
    S-->>Repo: 23505 (índice único)
    Repo-->>VM: ConflictoException
    V-->>A: ⚠️ "Ese horario acaba de ser reservado"
  end
  Note over S: RLS: solo participantes leen la cita
```

## 5. Modelo de dominio (clases)

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','primaryColor':'#E6EAFF','primaryBorderColor':'#2F2FE4','lineColor':'#5B5FD9','primaryTextColor':'#14247A'}}}%%
classDiagram
  direction LR
  class Usuario {
    +String id
    +String nombre
    +String identificador
    +Rol rol
    +Turno turno
    +Carrera? carrera
    +String? cubiculo
    +EstadoProfesor estadoProfesor
    +int anticipacionHoras
    +bool esTutor
    +nombreMostrar() String
  }
  class Grupo {
    +String clave «RN-05»
    +String materiaId
    +String? profesorId
    +String periodo
  }
  class ClaseHorario {
    +int diaSemana
    +String horaInicio
    +String horaFin
    +String salon «edificio·piso·salón»
    +bool esLaboratorio
  }
  class Franja {
    +int diaSemana
    +String horaInicio
    +String horaFin
    +String? lugar
  }
  class Cita {
    +DateTime fechaHora
    +PropositoCita proposito
    +ContextoCita contexto
    +EstadoCita estado
    +List~String~ alumnoIds
    +List~CierreCita~ cierres
    +List~String~ asistentes
    +int version «RNF-09»
  }
  class TrabajoTerminal {
    +String folio
    +EtapaTT etapa
    +List~String~ alumnoIds «1-4»
    +List~String~ directorIds «1-2»
    +List~String~ sinodalIds «3»
    +String? seguimientoId «1»
  }
  class ReglasCita {
    <<servicio de dominio>>
    +huecosDisponibles()
    +validarHorario()
    +aceptar() rechazar() cancelar()
    +proponerReagenda() responderReagenda()
    +registrarCierre() registrarAsistencia()
  }
  class ReglasTT {
    <<servicio de dominio>>
    +validarCompleto()
    +cuotas() «RN-07»
  }
  Usuario "1" --> "*" Franja : publica
  Usuario "1" --> "*" Grupo : imparte
  Grupo "1" *-- "*" ClaseHorario : sesiones
  Usuario "*" --> "*" Grupo : inscripción
  Cita "*" --> "1" Usuario : profesor
  Cita "*" --> "1..*" Usuario : alumnos
  Cita "*" --> "0..1" Grupo : contexto clase
  Cita "*" --> "0..1" TrabajoTerminal : contexto TT
  TrabajoTerminal "*" --> "*" Usuario : integrantes y profesores
  ReglasCita ..> Cita
  ReglasTT ..> TrabajoTerminal
```

## 6. Base de datos (ER, Supabase)

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','primaryColor':'#E6EAFF','primaryBorderColor':'#2F2FE4','lineColor':'#5B5FD9','primaryTextColor':'#14247A'}}}%%
erDiagram
  PERFILES ||--o{ FRANJAS : "publica"
  PERFILES ||--o{ GRUPOS : "imparte"
  MATERIAS ||--o{ GRUPOS : "se ofrece en"
  GRUPOS ||--o{ CLASES : "tiene sesiones"
  PERFILES ||--o{ INSCRIPCIONES : "alumno"
  GRUPOS ||--o{ INSCRIPCIONES : "contiene"
  PERFILES ||--o{ CITAS : "profesor / solicitante"
  GRUPOS |o--o{ CITAS : "contexto clase"
  TRABAJOS_TERMINALES |o--o{ CITAS : "contexto TT"
  CITAS ||--o{ NOTIFICACIONES : "genera"
  CITAS ||--o{ ALERTAS : "recordatorios"
  PERFILES ||--o{ NOTIFICACIONES : "recibe"
  PERFILES ||--o{ AMISTADES : "de / para"
  PERFILES ||--o{ EQUIPOS : "líder"
  MATERIAS ||--o{ EQUIPOS : "de la materia"

  PERFILES {
    text id PK "auth.users.id"
    text identificador "boleta / empleado"
    text rol "alumno, profesor, ..."
    text correo UK
    text correo_institucional UK
    text cubiculo
    int anticipacion_horas
  }
  CITAS {
    text id PK
    text profesor_id FK
    text solicitante_id FK
    text_array alumno_ids
    timestamptz fecha_hora "único por profesor si activa"
    text estado
    text proposito
    text contexto
    jsonb cierres
    int version
  }
  GRUPOS {
    text id PK
    text clave "RN-05"
    text materia_id FK
    text profesor_id FK
    text periodo
  }
  CLASES {
    text id PK
    text grupo_id FK
    int dia_semana
    time hora_inicio
    time hora_fin
    text salon
  }
  TRABAJOS_TERMINALES {
    text id PK
    text folio UK
    text etapa
    text_array alumno_ids
    text_array director_ids
    text_array sinodal_ids
    text seguimiento_id
  }
```

## 7. Navegación (RF-29, RNF-03)

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Inter, Roboto, sans-serif','lineColor':'#5B5FD9'}}}%%
flowchart LR
  Login["🔑 Login"] --> Shell{{"Barra inferior"}}
  Login -.-> Registro["📝 Registro<br/>(QR credencial)"]
  Login -.-> Recuperar["✉️ Recuperar"]
  Shell --> Inicio["🏠 Inicio"]
  Shell --> Citas["📅 Citas"]
  Shell --> Horario["🗓️ Horario"]
  Shell --> Perfil["👤 Perfil"]
  Inicio -- "1 toque" --> Solicitar["➕ Solicitar cita"]
  Inicio -- "1 toque" --> Responder["📥 Responder solicitudes"]
  Inicio --> Buscador["🔎 Buscar profesor"] --> Ficha["Ficha del profesor"] --> Solicitar
  Inicio --> TT["🧩 Trabajo Terminal"]
  Inicio --> Croquis["🗺️ Croquis ESCOM"]
  Citas --> Detalle["Detalle de cita"]
  Detalle --> QR["QR de asistencia"]
  Detalle --> Encuesta["Encuesta de cierre"]
  Detalle --> Croquis
  Horario --> Clase["Agregar / editar clase"]
  Horario --> Disponibilidad["⏰ Franjas"]
  Perfil --> Amigos["👥 Amigos"] --> HorarioAmigo["Horario del amigo"]
  Perfil --> Equipos["Equipos"]

  classDef tab fill:#2F2FE4,stroke:#14247A,color:#FFFFFF
  classDef clave fill:#E7F8EF,stroke:#0E9F6E,color:#0B4D36
  class Inicio,Citas,Horario,Perfil tab
  class Solicitar,Responder clave
```
