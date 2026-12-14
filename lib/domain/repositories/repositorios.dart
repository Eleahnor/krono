import '../models/cita.dart';
import '../models/usuario.dart';
import '../rules/reglas_cita.dart';

/// Contrato genérico de acceso a datos (capa Repository de MVVM).
///
/// Las vistas y ViewModels dependen de estas interfaces, nunca de SQLite o
/// Supabase directamente (inversión de dependencias, sesión F21).
abstract class Repositorio<T> {
  Future<List<T>> todos();
  Future<T?> porId(String id);
  Future<void> guardar(T item);
  Future<void> guardarVarios(List<T> items);
  Future<void> eliminar(String id);
}

/// Repositorio de citas con operaciones atómicas (RNF-09).
abstract class CitaRepository implements Repositorio<Cita> {
  /// Inserta la cita solo si la franja del profesor sigue libre. Lanza
  /// `ConflictoException` si alguien más la reservó primero.
  Future<void> crear(Cita cita);

  /// Guarda [nueva] solo si en el servidor sigue la misma versión que
  /// [anterior] (evita responder dos veces la misma solicitud o perder la
  /// encuesta de la otra parte). Lanza `ConflictoException` si cambió.
  Future<Cita> actualizarSi(Cita nueva, Cita anterior);

  /// Intervalos ocupados de un profesor sin exponer datos de otras citas
  /// (con backend se obtiene de una función segura del servidor).
  Future<List<Ocupado>> ocupadosDe(String profesorId);
}

/// Datos capturados en el formulario de registro (RF-01).
class DatosRegistro {
  final Rol rol;
  final String identificador;
  final String nombre;
  final String correo;
  final String password;
  final Turno turno;
  final Carrera? carrera;
  final String? planId;
  final int? semestre;
  final Genero genero;

  const DatosRegistro({
    required this.rol,
    required this.identificador,
    required this.nombre,
    required this.correo,
    required this.password,
    this.turno = Turno.matutino,
    this.carrera,
    this.planId,
    this.semestre,
    this.genero = Genero.noEspecificado,
  });
}

/// Autenticación y sesión (RF-01, RF-02, RF-05).
abstract class AuthRepository {
  /// Restaura la sesión persistida (token en almacenamiento seguro).
  Future<Usuario?> restaurarSesion();

  /// Inicia sesión con boleta, número de empleado o correo.
  Future<Usuario> iniciarSesion(String identificador, String password);

  Future<Usuario> registrar(DatosRegistro datos);

  Future<void> recuperarPassword(String correo);

  /// Vuelve a enviar el enlace para confirmar el correo de una cuenta nueva.
  Future<void> reenviarConfirmacion(String correo);

  Future<void> cerrarSesion();

  /// Inicio con Google (RF-02). Solo disponible con backend configurado.
  bool get soportaOAuth;
  Future<void> iniciarConGoogle();
}
