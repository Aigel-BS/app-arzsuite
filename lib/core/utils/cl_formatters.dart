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
    'almazan': 'almazán',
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

  /// Profesor: `MIGUEL ANGEL GAYTAN OLMOS` -> `Miguel Gaytán`,
  /// `LAURA ALMAZAN DE LA LUZ` -> `Laura Almazán` (Primer nombre y primer apellido real).
  static String professorName(String? raw, {bool lastNameFirst = false}) {
    if (raw == null || raw.trim().isEmpty) return 'Por asignar';
    final clean = raw
        .trim()
        .replaceFirst(RegExp(r'^\d+\s*'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    final rawWords = clean.split(' ');
    // Agrupar preposiciones ('de', 'del', 'la', 'las', 'los') con la palabra siguiente
    // para no cortar apellidos compuestos como "Almazán de la Luz" en "Laura de".
    const particles = {'de', 'del', 'la', 'las', 'el', 'los'};
    final List<String> tokens = [];
    int i = 0;
    while (i < rawWords.length) {
      if (particles.contains(rawWords[i].toLowerCase()) &&
          i + 1 < rawWords.length) {
        final buf = <String>[];
        while (i < rawWords.length &&
            particles.contains(rawWords[i].toLowerCase())) {
          buf.add(_capitalizeWord(rawWords[i]));
          i++;
        }
        if (i < rawWords.length) {
          buf.add(_capitalizeWord(rawWords[i]));
          i++;
        }
        tokens.add(buf.join(' '));
      } else {
        tokens.add(_capitalizeWord(rawWords[i]));
        i++;
      }
    }

    if (tokens.length <= 2) return tokens.join(' ');
    if (lastNameFirst) {
      final surnameIdx = tokens.length == 3 ? 1 : 2;
      return '${tokens[surnameIdx]} ${tokens[0]}';
    }
    if (tokens.length == 3) {
      // Ej: Nombre Apellido1 Apellido2 (incl. "Laura Almazán de la Luz") -> Nombre Apellido1
      return '${tokens[0]} ${tokens[1]}';
    }
    // 4+ tokens: Nombre1 Nombre2 Apellido1 Apellido2 -> Nombre1 Apellido1
    return '${tokens[0]} ${tokens[2]}';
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

  /// Extrae el total de minutos reales a partir de un rango (`"06:30 a 07:20"`)
  /// o de cadenas de duración (`"0.8 hrs"`, `"1.25 h"`, `"50 min"`, `"1 hora con 15 min"`).
  static int? _parseDurationMinutes({String? raw, String? timeRange}) {
    if (timeRange != null && timeRange.trim().isNotEmpty) {
      final rangeMatch = RegExp(
        r'(\d{1,2}):(\d{2})\s*(?:a|-|–|al?)\s*(\d{1,2}):(\d{2})',
        caseSensitive: false,
      ).firstMatch(timeRange);
      if (rangeMatch != null) {
        final startMin = int.parse(rangeMatch.group(1)!) * 60 +
            int.parse(rangeMatch.group(2)!);
        final endMin = int.parse(rangeMatch.group(3)!) * 60 +
            int.parse(rangeMatch.group(4)!);
        final diff = endMin - startMin;
        if (diff > 0) return diff;
      }
    }

    if (raw == null || raw.trim().isEmpty) return null;
    final s = raw.trim().replaceAll(RegExp(r'[()]'), '');

    // 1. Formato compuesto ej. "1 hora con 15 min" o "1 h 30 min"
    final compoundMatch = RegExp(
      r'(\d+)\s*(?:horas?|hrs?|h)\b(?:\s*(?:con|y)?\s*(\d+)\s*(?:minutos?|mins?|min|m)\b)?',
      caseSensitive: false,
    ).firstMatch(s);
    if (compoundMatch != null && !s.contains('.')) {
      final h = int.tryParse(compoundMatch.group(1)!) ?? 0;
      final m = int.tryParse(compoundMatch.group(2) ?? '0') ?? 0;
      final total = h * 60 + m;
      if (total > 0) return total;
    }

    // 2. Solo minutos ej. "50 min"
    final onlyMinMatch = RegExp(
      r'^(\d+)\s*(?:minutos?|mins?|min|m)\b',
      caseSensitive: false,
    ).firstMatch(s);
    if (onlyMinMatch != null) {
      final m = int.tryParse(onlyMinMatch.group(1)!);
      if (m != null && m > 0) return m;
    }

    // 3. Horas decimales ej. "0.8 hrs", "1.5 h", "1.25 hrs"
    final decimalHrMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:horas?|hrs?|h)\b',
      caseSensitive: false,
    ).firstMatch(s);
    if (decimalHrMatch != null) {
      final val = double.tryParse(decimalHrMatch.group(1)!);
      if (val != null && val > 0) {
        final rawMins = (val * 60).round();
        // Si venía redondeado a 1 decimal en horas (ej. 0.8 -> 48 min por 50/60=0.833, o 0.7 -> 42 min por 40/60=0.666),
        // ajustar al múltiplo de 5 minutos más cercano cuando la fracción original tenía 1 solo decimal.
        final fracParts = decimalHrMatch.group(1)!.split('.');
        if (fracParts.length == 2 && fracParts[1].length == 1) {
          return ((rawMins / 5).round() * 5);
        }
        return rawMins;
      }
    }

    return null;
  }

  /// Duración legible y natural:
  /// - Menos de 1 hora: `50 min`, `45 min`
  /// - Horas exactas: `1 hora`, `2 horas` (o `1 h`, `2 h` si `compact: true`)
  /// - Horas con minutos: `1 hora con 15 min` (o `1 h 15 min` si `compact: true`)
  static String duration(
    String? raw, {
    String? timeRange,
    bool compact = false,
  }) {
    final totalMin = _parseDurationMinutes(raw: raw, timeRange: timeRange);
    if (totalMin != null && totalMin > 0) {
      if (totalMin < 60) {
        return '$totalMin min';
      }
      final hrs = totalMin ~/ 60;
      final mins = totalMin % 60;
      if (compact) {
        return mins > 0 ? '$hrs h ${mins}m' : '$hrs h';
      }
      final hrWord = hrs == 1 ? '1 hora' : '$hrs horas';
      return mins > 0 ? '$hrWord con $mins min' : hrWord;
    }

    if (raw == null || raw.trim().isEmpty) return '';
    String s = raw.trim().replaceAll(RegExp(r'[()]'), '');
    s = s.replaceAll(
      RegExp(r'\b(hrs|hr|horas|hora)\b(\s+\1\b)*', caseSensitive: false),
      compact ? 'h' : 'hora',
    );
    s = s.replaceAll(
      RegExp(r'\b(mins|min|minutos|minuto)\b', caseSensitive: false),
      'min',
    );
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
