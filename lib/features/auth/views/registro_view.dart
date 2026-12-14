import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../data/repositories/auth_repository_impl.dart';
import '../../../domain/models/usuario.dart';
import '../../../data/providers.dart';
import '../../../domain/models/curricular.dart';
import '../../../domain/repositories/repositorios.dart';
import '../viewmodels/sesion_viewmodel.dart';
import 'confirmar_correo.dart';

/// Registro con validación en tiempo real de RN-01 a RN-04 (RF-01) y
/// registro asistido por QR de credencial (RF-03).
class RegistroView extends ConsumerStatefulWidget {
  const RegistroView({super.key});

  @override
  ConsumerState<RegistroView> createState() => _RegistroViewState();
}

class _RegistroViewState extends ConsumerState<RegistroView> {
  final _formKey = GlobalKey<FormState>();
  final _identificador = TextEditingController();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _password = TextEditingController();
  final _confirmar = TextEditingController();
  Rol _rol = Rol.alumno;
  Turno _turno = Turno.matutino;
  Carrera? _carrera;
  String? _planId;
  int _semestre = 1;
  bool _oculta = true;
  bool _enviando = false;

  bool get _alumno => _rol == Rol.alumno;

  @override
  void dispose() {
    for (final c in [_identificador, _nombre, _correo, _password, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  /// RF-03: lee el QR de la credencial y autocompleta la boleta si viene en
  /// el contenido. La URL del QR no se guarda.
  Future<void> _escanearCredencial() async {
    final contenido = await EscanerQrView.abrir(
      context,
      titulo: 'Credencial IPN',
      instrucciones:
          'Escanea el código QR de tu credencial. Solo usamos tu boleta; no guardamos el enlace.',
    );
    if (contenido == null || !mounted) return;
    final boleta = RegExp(
      r'(DAE63[A-Z0-9]\d{4}|\b\d{10}\b)',
    ).firstMatch(contenido.toUpperCase())?.group(0);
    if (boleta == null || Validadores.boleta(boleta) != null) {
      Avisos.info(
        context,
        'No pudimos leer tu boleta del QR. Captúrala manualmente.',
      );
      return;
    }
    setState(() => _identificador.text = boleta);
    Avisos.exito(context, 'Boleta detectada: $boleta');
  }

  Future<void> _registrar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_alumno) {
      final planes = ref.read(planesRegistroProvider).asData?.value;

      final planValido =
          planes?.any(
            (p) =>
                p.id == _planId &&
                p.activo &&
                p.carreraId.toLowerCase() == _carrera?.name &&
                _semestre >= 1 &&
                _semestre <= p.totalEtapas,
          ) ??
          false;

      if (!planValido) {
        Avisos.info(
          context,
          'Selecciona una carrera, un plan y una etapa válidos.',
        );
        return;
      }
    }
    setState(() => _enviando = true);
    try {
      await ref
          .read(sesionProvider.notifier)
          .registrar(
            DatosRegistro(
              rol: _rol,
              identificador: _identificador.text.trim(),
              nombre: _nombre.text.trim(),
              correo: _correo.text.trim(),
              password: _password.text,
              turno: _turno,
              carrera: _alumno ? _carrera : null,
              planId: _alumno ? _planId : null,
              semestre: _alumno ? _semestre : null,
            ),
          );
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } on ConfirmacionPendiente catch (e) {
      if (!mounted) return;
      await mostrarConfirmarCorreo(
        context,
        ref,
        correo: e.correo,
        mensaje: e.mensaje,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) Avisos.error(context, e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  // RN-01 a RN-04: selección de carrera, plan y semestre/nivel según catálogo académico.
  Widget _datosAcademicos() {
    final carrerasAsync = ref.watch(carrerasRegistroProvider);
    final planesAsync = ref.watch(planesRegistroProvider);

    if (carrerasAsync.isLoading || planesAsync.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (carrerasAsync.hasError || planesAsync.hasError) {
      return Column(
        children: [
          const Text('No se pudo cargar el catálogo académico.'),
          TextButton(
            onPressed: () {
              ref.invalidate(carrerasRegistroProvider);
              ref.invalidate(planesRegistroProvider);
            },
            child: const Text('Reintentar'),
          ),
        ],
      );
    }

    final carreras = carrerasAsync.asData?.value ?? [];
    final planes = planesAsync.asData?.value ?? [];

    final carrerasDisponibles = Carrera.values
        .where((c) => carreras.any((r) => r.id.toLowerCase() == c.name))
        .toList();

    final planesDisponibles = planes
        .where((p) => p.activo && p.carreraId.toLowerCase() == _carrera?.name)
        .toList();

    PlanEstudio? planSeleccionado;

    for (final plan in planesDisponibles) {
      if (plan.id == _planId) {
        planSeleccionado = plan;
        break;
      }
    }

    final porNiveles = planSeleccionado?.porNiveles ?? false;
    final totalEtapas = planSeleccionado?.totalEtapas ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),

        DropdownButtonFormField<Carrera>(
          initialValue: carrerasDisponibles.contains(_carrera)
              ? _carrera
              : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Carrera',
            prefixIcon: Icon(Icons.school_outlined),
          ),
          items: [
            for (final carrera in carrerasDisponibles)
              DropdownMenuItem(
                value: carrera,
                child: Text(
                  carreras
                      .firstWhere((r) => r.id.toLowerCase() == carrera.name)
                      .nombre,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          validator: (v) => v == null ? 'Selecciona tu carrera' : null,
          onChanged: _enviando
              ? null
              : (v) => setState(() {
                  _carrera = v;
                  _planId = null;
                  _semestre = 1;
                }),
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey('plan-${_carrera?.name}'),
          initialValue: planSeleccionado?.id,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Plan de estudios',
            prefixIcon: Icon(Icons.menu_book_outlined),
          ),
          items: [
            for (final plan in planesDisponibles)
              DropdownMenuItem(
                value: plan.id,
                child: Text(
                  '${plan.anio} — '
                  '${plan.porNiveles ? "Por niveles" : "Por semestres"}',
                ),
              ),
          ],
          validator: (v) => v == null ? 'Selecciona tu plan de estudios' : null,
          onChanged: _carrera == null || _enviando
              ? null
              : (v) => setState(() {
                  _planId = v;
                  _semestre = 1;
                }),
        ),

        const SizedBox(height: 12),

        if (planSeleccionado != null)
          DropdownButtonFormField<int>(
            key: ValueKey('etapa-$_planId'),
            initialValue: _semestre <= totalEtapas ? _semestre : 1,
            decoration: InputDecoration(
              labelText: porNiveles ? 'Nivel actual' : 'Semestre actual',
              prefixIcon: const Icon(Icons.layers_outlined),
            ),
            items: [
              for (var i = 1; i <= totalEtapas; i++)
                DropdownMenuItem(
                  value: i,
                  child: Text('${porNiveles ? "Nivel" : "Semestre"} $i'),
                ),
            ],
            onChanged: _enviando ? null : (v) => setState(() => _semestre = v!),
          ),
      ],
    );
  }

  //
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Crear cuenta')),
    body: Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<Rol>(
            segments: const [
              ButtonSegment(
                value: Rol.alumno,
                label: Text('Alumno'),
                icon: Icon(Icons.school_outlined),
              ),
              ButtonSegment(
                value: Rol.profesor,
                label: Text('Profesor'),
                icon: Icon(Icons.co_present_outlined),
              ),
            ],
            selected: {_rol},
            onSelectionChanged: (s) => setState(() {
              _rol = s.first;
              _identificador.clear();
            }),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _identificador,
            keyboardType: _alumno ? TextInputType.text : TextInputType.number,
            textCapitalization: TextCapitalization.characters,
            maxLength: 10,
            decoration: InputDecoration(
              labelText: _alumno ? 'Boleta' : 'Número de empleado',
              helperText: _alumno
                  ? '10 dígitos (AAAA 63 CCCC) o boleta de movilidad DAE63…'
                  : 'De 5 a 10 dígitos',
              prefixIcon: const Icon(Icons.badge_outlined),
              suffixIcon: _alumno
                  ? IconButton(
                      tooltip: 'Escanear QR de credencial',
                      icon: const Icon(Icons.qr_code_scanner),
                      onPressed: _escanearCredencial,
                    )
                  : null,
            ),
            validator: _alumno
                ? Validadores.boleta
                : Validadores.numeroEmpleado,
          ),
          if (_alumno &&
              Validadores.boleta(_identificador.text) == null &&
              !Validadores.esBoletaEscom(_identificador.text) &&
              !Validadores.esBoletaMovilidad(_identificador.text))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Tu boleta no es de ESCOM (63). Se acepta por cambio de carrera.',
                style: context.textos.bodySmall,
              ),
            ),
          TextFormField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Nombre completo',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) => Validadores.requerido(v, 'El nombre'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _correo,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              labelText: _alumno ? 'Correo' : 'Correo institucional',
              hintText: _alumno ? null : 'nombre@ipn.mx',
              helperText: _alumno
                  ? 'Personal o institucional; te enviaremos un enlace para confirmarlo'
                  : 'Solo @ipn.mx; te enviaremos un enlace para confirmarlo',
              helperMaxLines: 2,
              prefixIcon: const Icon(Icons.email_outlined),
            ),
            validator: (v) =>
                Validadores.correoRegistro(v, esProfesor: !_alumno),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<Turno>(
            initialValue: _turno,
            decoration: const InputDecoration(labelText: 'Turno'),
            items: [
              for (final t in Turno.values)
                DropdownMenuItem(value: t, child: Text(t.etiqueta)),
            ],
            onChanged: (v) => setState(() => _turno = v!),
          ),
          /*if (_alumno) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<Carrera>(
                initialValue: _carrera,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Carrera'),
                items: [for (final c in Carrera.values) DropdownMenuItem(value: c, child: Text(c.nombre))],
                onChanged: (v) => setState(() => _carrera = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _semestre,
                decoration: const InputDecoration(labelText: 'Semestre'),
                items: [for (var s = 1; s <= 12; s++) DropdownMenuItem(value: s, child: Text('$s'))],
                onChanged: (v) => setState(() => _semestre = v!),
              ),
            ],*/
          if (_alumno) _datosAcademicos(),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            obscureText: _oculta,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Contraseña',
              helperText: 'Mínimo 8 caracteres, con letras y números',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _oculta ? 'Mostrar contraseña' : 'Ocultar contraseña',
                icon: Icon(_oculta ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _oculta = !_oculta),
              ),
            ),
            validator: Validadores.password,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmar,
            obscureText: _oculta,
            decoration: const InputDecoration(
              labelText: 'Confirmar contraseña',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (v) =>
                v != _password.text ? 'Las contraseñas no coinciden' : null,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _enviando ? null : _registrar,
            child: _enviando
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Crear cuenta'),
          ),
        ],
      ),
    ),
  );
}
