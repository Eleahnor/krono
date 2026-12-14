import 'package:intl/intl.dart';

/// Utilidades de fechas y horas compartidas por todas las capas.
class Fechas {
  const Fechas._();

  static final _corta = DateFormat("EEE d MMM · HH:mm", 'es_MX');
  static final _larga = DateFormat("EEEE d 'de' MMMM · HH:mm", 'es_MX');
  static final _dia = DateFormat("EEE d MMM", 'es_MX');
  static final _hora = DateFormat('HH:mm', 'es_MX');

  static String corta(DateTime f) => _corta.format(f.toLocal());
  static String larga(DateTime f) => _larga.format(f.toLocal());
  static String dia(DateTime f) => _dia.format(f.toLocal());
  static String hora(DateTime f) => _hora.format(f.toLocal());

  /// Convierte "HH:mm" a minutos desde la medianoche.
  static int minutos(String hhmm) {
    final partes = hhmm.split(':');
    return int.parse(partes[0]) * 60 + int.parse(partes[1]);
  }

  /// Convierte minutos desde la medianoche a "HH:mm".
  static String hhmm(int minutos) {
    final h = (minutos ~/ 60).toString().padLeft(2, '0');
    final m = (minutos % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  static DateTime soloDia(DateTime f) => DateTime(f.year, f.month, f.day);

  static bool mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// ¿Se traslapan los intervalos [inicioA, finA) y [inicioB, finB)?
  static bool traslapan(int inicioA, int finA, int inicioB, int finB) =>
      inicioA < finB && inicioB < finA;

  /// Texto relativo amable: "en 2 h", "hace 3 días", etc.
  static String relativa(DateTime f, {DateTime? ahora}) {
    final ref = ahora ?? DateTime.now();
    final diff = f.difference(ref);
    final abs = diff.abs();
    String cantidad;
    if (abs.inMinutes < 60) {
      cantidad = '${abs.inMinutes} min';
    } else if (abs.inHours < 24) {
      cantidad = '${abs.inHours} h';
    } else {
      final d = abs.inDays;
      cantidad = '$d ${d == 1 ? 'día' : 'días'}';
    }
    return diff.isNegative ? 'hace $cantidad' : 'en $cantidad';
  }
}
