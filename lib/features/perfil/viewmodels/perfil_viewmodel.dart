import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/providers.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

final perfilViewModelProvider = Provider<PerfilViewModel>(PerfilViewModel.new);

/// Edición de perfil y preferencias (RF-04).
class PerfilViewModel {
  final Ref ref;
  PerfilViewModel(this.ref);

  /// Guarda el perfil verificando que los correos sean únicos (RN-04).
  Future<void> guardar(Usuario actualizado) async {
    final cat = await ref.read(catalogoProvider.future);
    for (final otro in cat.usuarios.where((u) => u.id != actualizado.id)) {
      final correos = {otro.correo?.toLowerCase(), otro.correoInstitucional?.toLowerCase()}..remove(null);
      if (actualizado.correo != null && correos.contains(actualizado.correo!.toLowerCase())) {
        throw const AppException('Ese correo personal ya está registrado.');
      }
      if (actualizado.correoInstitucional != null &&
          correos.contains(actualizado.correoInstitucional!.toLowerCase())) {
        throw const AppException('Ese correo institucional ya está registrado.');
      }
    }
    await ref.read(sesionProvider.notifier).actualizarPerfil(actualizado);
  }

  /// Toma o elige una foto y la copia al almacenamiento privado de la app.
  Future<void> cambiarFoto(ImageSource fuente) async {
    final yo = ref.read(usuarioActualProvider);
    final archivo = await ImagePicker().pickImage(
      source: fuente,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 80, // fotos comprimidas (RNF-11, RNF-14)
    );
    if (archivo == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final destino = p.join(dir.path, 'foto_${yo.id}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(archivo.path).copy(destino);
    final anterior = yo.fotoPath;
    await ref.read(sesionProvider.notifier).actualizarPerfil(yo.copyWith(fotoPath: destino));
    if (anterior != null && anterior != destino) {
      final f = File(anterior);
      if (await f.exists()) await f.delete();
    }
  }

  Future<void> quitarFoto() async {
    final yo = ref.read(usuarioActualProvider);
    await ref.read(sesionProvider.notifier).actualizarPerfil(yo.copyWith(fotoPath: null));
  }
}
