/// Reglas centralizadas de formato de datos (Sección 4.4 del Sistema de Diseño:
/// "Los datos, como los diría recepción").
class ClFormatters {
  static const Map<String, String> _accentCorrections = {
    'natacion': 'natación',
    'acondicionamiento': 'acondicionamiento',
    'fisico': 'físico',
    'artistica': 'artística',
    'gimnasia': 'gimnasia',
    'basquetbol': 'básquetbol',
    'futbol': 'fútbol',
    'voleibol': 'voleibol',
    'ingles': 'inglés',
    'frances': 'francés',
    'arabe': 'árabe',
    'libanes': 'libanés',
    'musica': 'música',
    'computacion': 'computación',
    'meditacion': 'meditación',
    'salon': 'salón',
    'clinica': 'clínica',
    'medico': 'médico',
    'gaytan': 'gaytán',
    'angel': 'ángel',
    'jose': 'josé',
    'maria': 'maría',
    'lucia': 'lucía',
    'raul': 'raúl',
    'ivan': 'iván',
    'oscar': 'óscar',
    'cesar': 'césar',
    'hector': 'héctor',
    'victor': 'víctor',
    'andres': 'andrés',
    'sofia': 'sofía',
    'monica': 'mónica',
    'veronica': 'verónica',
    'perez': 'pérez',
    'lopez': 'lópez',
    'gomez': 'gómez',
    'martinez': 'martínez',
    'rodriguez': 'rodríguez',
    'hernandez': 'hernández',
    'gonzalez': 'gonzález',
    'sanchez': 'sánchez',
    'ramirez': 'ramírez',
    'garcia': 'garcía',
    'diaz': 'díaz',
  };

  /// Actividad: `ACADEMIA DE DANZA` -> `Academia de danza` (Mayúscula inicial y acentos completos).
  static String activityName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Actividad';
    final clean = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final words = clean.split(' ').map((w) {
      final lower = w.toLowerCase();
      return _accentCorrections[lower] ?? lower;
    }).toList();
    if (words.isEmpty) return clean;
    final joined = words.join(' ');
    return joined[0].toUpperCase() + joined.substring(1);
  }

  /// Profesor: `MIGUEL ANGEL GAYTAN OLMOS` -> `Miguel Gaytán` (Primer nombre y primer apellido).
  static String professorName(String? raw, {bool lastNameFirst = false}) {
    if (raw == null || raw.trim().isEmpty) return 'Por asignar';
    final clean = raw
        .trim()
        .replaceFirst(RegExp(r'^\d+\s*'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    final parts = clean.split(' ').map(_capitalizeWord).toList();
    if (parts.length <= 2) return parts.join(' ');
    if (lastNameFirst) {
      return '${parts[2]} ${parts[0]}';
    }
    if (parts.length == 3) {
      // Ej: Nombre Apellido1 Apellido2 -> Nombre Apellido1
      return '${parts[0]} ${parts[1]}';
    }
    // 4+ palabras (first_name + last_name): Nombre1 Nombre2 Apellido1 Apellido2 -> Nombre1 Apellido1
    return '${parts[0]} ${parts[2]}';
  }

  /// Nombre de socio limpio: quita números iniciales y capitaliza cada palabra.
  static String memberName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Socio';
    final clean = raw
        .trim()
        .replaceFirst(RegExp(r'^\d+\s*'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    return clean.split(' ').map(_capitalizeWord).join(' ');
  }

  /// Lugar: `4To Piso` -> `Hermes, 4.º piso` (Primero la unidad, luego el espacio).
  static String location(String? raw, {String? unit}) {
    if (raw == null || raw.trim().isEmpty) {
      return unit?.isNotEmpty == true ? unit! : 'Centro Libanés';
    }
    String clean = raw.trim();
    clean = clean.replaceAllMapped(
      RegExp(r'(\d+)\s*(?:to|er|do|ro|vo|mo|no|o|º|°)\s*piso', caseSensitive: false),
      (m) => '${m[1]}.º piso',
    );
    if (clean == clean.toUpperCase() && clean.length > 2) {
      clean = clean[0].toUpperCase() + clean.substring(1).toLowerCase();
    }
    if (unit != null &&
        unit.trim().isNotEmpty &&
        !clean.toLowerCase().contains(unit.trim().toLowerCase())) {
      return '${_capitalizeWord(unit.trim())}, ${clean[0].toLowerCase()}${clean.substring(1)}';
    }
    return clean;
  }

  /// Duración: `(1 hrs hrs)` -> `1 h` o `45 min` (Sin punto y sin plural).
  static String duration(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    String s = raw.trim().replaceAll(RegExp(r'[()]'), '');
    s = s.replaceAll(RegExp(r'\b(hrs|hr|horas|hora)\b(\s+\1\b)*', caseSensitive: false), 'h');
    s = s.replaceAll(RegExp(r'\b(mins|min|minutos|minuto)\b', caseSensitive: false), 'min');
    s = s.replaceAll(RegExp(r'\bh\s+h\b'), 'h');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static const List<String> _monthsShort = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static const List<String> _weekdaysShort = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  /// Fecha: `Hoy`, `Mañana` o `Mar 6 oct` (El año, solo si no es el actual).
  static String friendlyDate(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;

    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    if (diff == -1) return 'Ayer';

    final wd = _weekdaysShort[(date.weekday - 1).clamp(0, 6)];
    final mo = _monthsShort[(date.month - 1).clamp(0, 11)];
    if (date.year == ref.year) {
      return '$wd ${date.day} $mo';
    }
    return '${date.day} $mo ${date.year}';
  }

  /// Fecha corta sin día de semana: `6 oct` o `6 oct 2025`.
  static String shortDate(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final mo = _monthsShort[(date.month - 1).clamp(0, 11)];
    if (date.year == ref.year) {
      return '${date.day} $mo';
    }
    return '${date.day} $mo ${date.year}';
  }

  /// Dato vacío: nunca texto de relleno ("Sin registro").
  static String emptyOrValue(String? value, {String fallback = 'Sin registro'}) {
    if (value == null) return fallback;
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.toLowerCase() == 'null' ||
        trimmed.toLowerCase().startsWith('espacio para registro') ||
        trimmed.toLowerCase() == 'no registrado' ||
        trimmed.toLowerCase() == 'n/a') {
      return fallback;
    }
    return trimmed;
  }

  static String _capitalizeWord(String w) {
    if (w.isEmpty) return w;
    final lower = w.toLowerCase();
    if (const {'de', 'del', 'la', 'las', 'el', 'los', 'y', 'en', 'a'}.contains(lower)) {
      return lower;
    }
    final accented = _accentCorrections[lower] ?? lower;
    return accented[0].toUpperCase() + accented.substring(1);
  }
}
