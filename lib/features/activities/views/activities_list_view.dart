import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:app_arzsuite/core/network/api_endpoints.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/utils/cl_cached_image.dart';
import 'package:app_arzsuite/core/utils/cl_formatters.dart';
import 'package:app_arzsuite/core/widgets/cl_components.dart';
import 'package:app_arzsuite/core/widgets/responsive_container.dart';
import 'package:app_arzsuite/core/widgets/main_layout.dart';
import 'package:app_arzsuite/features/activities/models/activity_model.dart';
import 'package:app_arzsuite/features/activities/providers/family_agenda_provider.dart';
import 'package:app_arzsuite/features/activities/views/activity_subscription_view.dart';
import 'package:app_arzsuite/features/clinics/models/clinic_model.dart';
import 'package:app_arzsuite/features/clinics/providers/clinics_provider.dart';
import 'package:app_arzsuite/features/clinics/views/clinic_subscription_view.dart';
import 'package:app_arzsuite/features/home/views/home_view.dart';
import 'package:app_arzsuite/features/profile/providers/profile_provider.dart';
import '../providers/activities_provider.dart';
import '../../../core/providers/auth_provider.dart';

/// Recorrido 03 · Actividades (Pantallas 3.1 Catálogo y 3.2 Filtros).
/// - Mosaicos verticales con foto (`ClPhotoTile` alto 236), corazón de favoritos arriba a la derecha,
///   píldora de categoría arriba a la izquierda, horario + unidad debajo del título y un solo indicador de estado.
/// - Hoja de filtros 3.2 con DÍA, HORARIO, PARA y UNIDAD + conteo vivo en el botón: `"Ver N actividades"`.
class ActivitiesListView extends ConsumerStatefulWidget {
  final bool isSubscribed;
  final bool useLayout;

  const ActivitiesListView({
    super.key,
    required this.isSubscribed,
    this.useLayout = true,
  });

  @override
  ConsumerState<ActivitiesListView> createState() => _ActivitiesListViewState();
}

class _CatalogEntry {
  final ActivityModel? activity;
  final ClinicModel? clinic;

  const _CatalogEntry.activity(ActivityModel this.activity) : clinic = null;
  const _CatalogEntry.clinic(ClinicModel this.clinic) : activity = null;

  bool get isClinic => clinic != null;
}

class _ActivitiesListViewState extends ConsumerState<ActivitiesListView> {
  String _catalogType = 'all'; // 'all' | 'activities' | 'clinics'
  final Set<int> _selectedWeekdays = {}; // 1 = Lun ... 6 = Sáb, 7 = Dom
  String? _selectedTimeSlot; // 'Mañana' | 'Tarde' | 'Noche'
  final Set<int> _selectedHours = {}; // Horas exactas 6..21 (06:00..21:00)
  String? _selectedAudience; // 'Adultos' | 'Niños' | '60 y más'
  String? _selectedClub; // 'Hermes' | 'Glaciar' | etc.
  bool _onlyToday = false;
  bool _onlyFavorites = false;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _sheetFilterCount {
    int count = 0;
    if (_catalogType != 'all') count++;
    if (_selectedWeekdays.isNotEmpty) count++;
    if (_selectedTimeSlot != null) count++;
    if (_selectedHours.isNotEmpty) count++;
    if (_selectedAudience != null) count++;
    if (_selectedClub != null) count++;
    return count;
  }

  bool get _hasAnyFilter =>
      _sheetFilterCount > 0 || _onlyToday || _onlyFavorites;

  void _resetFilters() {
    setState(() {
      _catalogType = 'all';
      _selectedWeekdays.clear();
      _selectedTimeSlot = null;
      _selectedHours.clear();
      _selectedAudience = null;
      _selectedClub = null;
      _onlyToday = false;
      _onlyFavorites = false;
    });
  }

  void _openCarnet(BuildContext context) {
    final profile = ref.read(profileProvider).valueOrNull;
    final member = ref.read(authProvider);

    final rawName = profile?.fullname ?? member?.firstName ?? 'Socio';
    final cleanName = ClFormatters.memberName(rawName);
    final memberNum =
        profile?.entityid ?? member?.membershipNumber ?? '1045701';
    final id = profile?.id.toString() ?? member?.id ?? '1';
    final roleLabel = (member?.isTitular ?? true) ? 'Socio titular' : 'Asociado';

    showClCarnetSheet(
      context: context,
      fullName: cleanName,
      memberNumber: memberNum,
      roleLabel: roleLabel,
      qrWidget: QrImageView(
        data: 'MEMBER:$memberNum:$id',
        version: QrVersions.auto,
        size: 210,
        padding: EdgeInsets.zero,
      ),
    );
  }

  static int? _parseStartHour(String horaInicio) {
    final parts = horaInicio.split(':');
    if (parts.isEmpty) return null;
    return int.tryParse(parts.first);
  }

  static String _formatHourChip(int hour) =>
      '${hour.toString().padLeft(2, '0')}:00';

  static String _currentHm(DateTime now) =>
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

  static String _todayYmd(DateTime now) =>
      '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  static bool _scheduleMatchesCriteria(
    ActivityScheduleModel h, {
    required bool onlyToday,
    required int todayWeekday,
    required String nowHm,
    required Set<int> weekdays,
    String? timeSlot,
    required Set<int> selectedHours,
  }) {
    if (h.diaSemana < 1 || h.diaSemana > 7) return false;

    if (onlyToday) {
      if (h.diaSemana != todayWeekday) return false;
      final endHm =
          h.horaFin.length >= 5 ? h.horaFin.substring(0, 5) : '23:59';
      // Descartar horarios que ya terminaron hoy (misma regla que ActivitySubscriptionView)
      if (nowHm.compareTo(endHm) >= 0) return false;
    }

    if (weekdays.isNotEmpty && !weekdays.contains(h.diaSemana)) {
      return false;
    }

    final hour = _parseStartHour(h.horaInicio);
    if (timeSlot != null) {
      if (hour == null) return false;
      if (timeSlot == 'Mañana' && hour >= 12) return false;
      if (timeSlot == 'Tarde' && (hour < 12 || hour >= 18)) return false;
      if (timeSlot == 'Noche' && hour < 18) return false;
    }

    if (selectedHours.isNotEmpty) {
      if (hour == null || !selectedHours.contains(hour)) return false;
    }

    return true;
  }

  static List<int> _collectAvailableHours(
    List<ActivityModel> activities, {
    List<ClinicModel> clinics = const [],
    String catalogType = 'all',
  }) {
    final hours = <int>{};
    if (catalogType != 'clinics') {
      for (final a in activities) {
        for (final g in a.grupos) {
          for (final eq in g.equipos) {
            for (final h in eq.horarios) {
              final hour = _parseStartHour(h.horaInicio);
              if (hour != null && hour >= 0 && hour <= 23) {
                hours.add(hour);
              }
            }
          }
        }
      }
    }
    if (catalogType != 'activities') {
      for (final c in clinics) {
        final hour = c.startHour;
        if (hour != null && hour >= 0 && hour <= 23) {
          hours.add(hour);
        }
      }
    }
    if (hours.isEmpty) {
      return List<int>.generate(15, (i) => i + 6); // 06:00 .. 20:00
    }
    return hours.toList()..sort();
  }

  static bool _clinicMatchesAudience(ClinicModel clinic, String audience) {
    final text = '${clinic.name} ${clinic.description ?? ''}'.toLowerCase();
    final isExplicitKids = text.contains('infantil') || text.contains('niñ');
    if (audience == 'Niños') return true;
    if ((audience == '60 y más' || audience == 'Adultos') && isExplicitKids) {
      return false;
    }
    return true;
  }

  static bool _matchesAudience(ActivityModel activity, String audience) {
    if (activity.grupos.isEmpty) return true;
    for (final g in activity.grupos) {
      final minA = g.edadMin;
      final maxA = g.edadMax;
      if (audience == 'Niños') {
        if ((maxA != null && maxA <= 17) ||
            (minA != null && minA < 15 && (maxA == null || maxA <= 17)) ||
            g.nombre.toLowerCase().contains('infantil') ||
            g.nombre.toLowerCase().contains('niñ') ||
            activity.nombre.toLowerCase().contains('infantil')) {
          return true;
        }
      } else if (audience == '60 y más') {
        if ((minA == null || minA <= 65) && (maxA == null || maxA >= 60)) {
          return true;
        }
      } else if (audience == 'Adultos') {
        if ((minA == null || minA >= 15 || maxA == null || maxA >= 18) &&
            !(maxA != null && maxA < 15)) {
          return true;
        }
      }
    }
    return false;
  }

  static String _shortCategoryPill(ActivityModel activity) {
    final lowerName = activity.nombre.toLowerCase();
    if (lowerName.contains('danza') ||
        lowerName.contains('baile') ||
        lowerName.contains('árabe') ||
        lowerName.contains('arabe') ||
        lowerName.contains('salsa') ||
        lowerName.contains('tango') ||
        lowerName.contains('flamenco') ||
        lowerName.contains('ballet')) {
      return 'Danza';
    }
    if (lowerName.contains('aqua') ||
        lowerName.contains('natación') ||
        lowerName.contains('natacion') ||
        lowerName.contains('nado')) {
      return 'Acuáticas';
    }
    if (lowerName.contains('francés') ||
        lowerName.contains('frances') ||
        lowerName.contains('inglés') ||
        lowerName.contains('ingles') ||
        lowerName.contains('idioma')) {
      return 'Idiomas';
    }
    if (lowerName.contains('pilates') ||
        lowerName.contains('yoga') ||
        lowerName.contains('tai chi') ||
        lowerName.contains('medita')) {
      return 'Bienestar';
    }
    if (lowerName.contains('acondicionamiento') ||
        lowerName.contains('pesas') ||
        lowerName.contains('funcional') ||
        lowerName.contains('trx') ||
        lowerName.contains('spinning') ||
        lowerName.contains('bikla') ||
        lowerName.contains('box')) {
      return 'Fuerza';
    }
    if (lowerName.contains('tenis') ||
        lowerName.contains('pádel') ||
        lowerName.contains('padel') ||
        lowerName.contains('squash') ||
        lowerName.contains('frontón') ||
        lowerName.contains('fronton') ||
        lowerName.contains('badminton')) {
      return 'Raqueta';
    }
    switch (activity.tipo) {
      case 'cultural':
      case 'arte':
        return 'Arte';
      case 'deporte_equipo':
        return 'Equipo';
      case 'deporte_individual':
        return 'Deporte';
      case 'fitness':
        return 'Fuerza';
      case 'recreativa':
        return 'Club';
      default:
        return activity.tipo != null && activity.tipo!.isNotEmpty
            ? ClFormatters.activityName(activity.tipo!.replaceAll('_', ' '))
            : 'Club';
    }
  }

  String _buildTileSubtitle(ActivityModel activity) {
    final now = DateTime.now();
    final todayWeekday = now.weekday;
    final nowHm = _currentHm(now);
    final hasScheduleFilter = _onlyToday ||
        _selectedWeekdays.isNotEmpty ||
        _selectedTimeSlot != null ||
        _selectedHours.isNotEmpty;

    final Set<int> days = {};
    final Set<String> matchingTimesToday = {};
    String? earliestTime;
    String? firstArea;

    for (final g in activity.grupos) {
      for (final eq in g.equipos) {
        for (final h in eq.horarios) {
          if (hasScheduleFilter &&
              !_scheduleMatchesCriteria(
                h,
                onlyToday: _onlyToday,
                todayWeekday: todayWeekday,
                nowHm: nowHm,
                weekdays: _selectedWeekdays,
                timeSlot: _selectedTimeSlot,
                selectedHours: _selectedHours,
              )) {
            continue;
          }
          if (h.diaSemana >= 1 && h.diaSemana <= 7) {
            days.add(h.diaSemana);
          }
          if (h.horaInicio.length >= 5) {
            final t = h.horaInicio.substring(0, 5);
            if (_onlyToday) {
              matchingTimesToday.add(t);
            }
            if (earliestTime == null || t.compareTo(earliestTime) < 0) {
              earliestTime = t;
            }
          }
          firstArea ??= (h.areaName?.trim().isNotEmpty == true
              ? h.areaName!.trim()
              : (h.lugar?.trim().isNotEmpty == true ? h.lugar!.trim() : null));
        }
      }
    }

    const shortDays = ['', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    String? scheduleLine;
    if (_onlyToday && matchingTimesToday.isNotEmpty) {
      final sortedTimes = matchingTimesToday.toList()..sort();
      final timesLabel = sortedTimes.length <= 2
          ? sortedTimes.join(', ')
          : '${sortedTimes.take(2).join(', ')} (+${sortedTimes.length - 2})';
      scheduleLine = 'Hoy · $timesLabel';
    } else if (days.isNotEmpty) {
      final sorted = days.toList()..sort();
      String daysText;
      if (sorted.length >= 4 &&
          sorted.last - sorted.first == sorted.length - 1) {
        daysText =
            '${shortDays[sorted.first]} a ${shortDays[sorted.last].toLowerCase()}';
      } else if (sorted.length == 2) {
        daysText =
            '${shortDays[sorted[0]]} y ${shortDays[sorted[1]].toLowerCase()}';
      } else if (sorted.length == 1) {
        daysText = shortDays[sorted.first];
      } else {
        daysText = sorted.take(3).map((d) => shortDays[d]).join(', ');
      }
      scheduleLine =
          earliestTime != null ? '$daysText · $earliestTime' : daysText;
    }

    final rawClub = (activity.clubName ?? 'Hermes y Glaciar')
        .replaceAll('Centro Libanés - ', '')
        .trim();
    final locationLine = firstArea != null
        ? ClFormatters.location(firstArea, unit: rawClub)
        : ClFormatters.location(rawClub);

    if (scheduleLine != null && scheduleLine.isNotEmpty) {
      return '$scheduleLine\n$locationLine';
    }
    return locationLine;
  }

  String _buildClinicTileSubtitle(ClinicModel clinic) {
    const shortDays = ['', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    String? scheduleLine;
    if (_onlyToday) {
      scheduleLine = 'Hoy · ${clinic.startTime}';
    } else if (clinic.weekdays.isNotEmpty) {
      final sorted = [...clinic.weekdays]..sort();
      String daysText;
      if (sorted.length >= 4 &&
          sorted.last - sorted.first == sorted.length - 1) {
        daysText =
            '${shortDays[sorted.first]} a ${shortDays[sorted.last].toLowerCase()}';
      } else if (sorted.length == 2) {
        daysText =
            '${shortDays[sorted[0]]} y ${shortDays[sorted[1]].toLowerCase()}';
      } else if (sorted.length == 1) {
        daysText = shortDays[sorted.first];
      } else {
        daysText = sorted.take(3).map((d) => shortDays[d]).join(', ');
      }
      scheduleLine = '$daysText · ${clinic.startTime}';
    } else if (clinic.daysOfWeek.trim().isNotEmpty) {
      scheduleLine = '${clinic.daysOfWeek.trim()} · ${clinic.startTime}';
    }

    final rawClub = clinic.clubName.replaceAll('Centro Libanés - ', '').trim();
    final area = (clinic.areaName?.trim().isNotEmpty == true)
        ? clinic.areaName!.trim()
        : null;
    final locationLine = area != null
        ? ClFormatters.location(area, unit: rawClub)
        : ClFormatters.location(rawClub);

    if (scheduleLine != null && scheduleLine.isNotEmpty) {
      return '$scheduleLine\n$locationLine';
    }
    return locationLine;
  }

  static String _normalizeSearch(String? value) {
    if (value == null || value.isEmpty) return '';
    return value
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .trim();
  }

  List<ActivityModel> _applyFilters(
    List<ActivityModel> activities, {
    required Set<int> weekdays,
    String? timeSlot,
    required Set<int> selectedHours,
    String? audience,
    String? club,
    required bool onlyToday,
    required bool onlyFavorites,
    required Set<int> favoriteIds,
    required String query,
    required dynamic profile,
  }) {
    final now = DateTime.now();
    final todayWeekday = now.weekday;
    final nowHm = _currentHm(now);
    final todayStr = _todayYmd(now);
    final hasScheduleFilter = onlyToday ||
        weekdays.isNotEmpty ||
        timeSlot != null ||
        selectedHours.isNotEmpty;
    final normQuery = _normalizeSearch(query);
    final bool anyNameMatchesQuery = normQuery.isNotEmpty &&
        activities.any((a) => _normalizeSearch(a.nombre).contains(normQuery));

    return activities.where((activity) {
      final bool hasClubAccess = profile == null ||
          profile.clubAccess.isEmpty ||
          profile.clubAccess.contains(activity.clubId);
      if (!hasClubAccess) return false;

      if (!widget.isSubscribed) {
        // Excluir actividades que no tienen ningún horario cargado
        final hasAnySchedule = activity.grupos
            .any((g) => g.equipos.any((eq) => eq.horarios.isNotEmpty));
        if (!hasAnySchedule) return false;

        if (onlyFavorites && !favoriteIds.contains(activity.id)) {
          return false;
        }
        if (club != null) {
          final cleanClub = (activity.clubName ?? '')
              .replaceAll('Centro Libanés - ', '')
              .trim();
          if (cleanClub.toLowerCase() != club.toLowerCase()) return false;
        }
        if (onlyToday &&
            activity.fechaFin != null &&
            activity.fechaFin!.trim().length >= 10 &&
            activity.fechaFin!.trim().substring(0, 10).compareTo(todayStr) < 0) {
          return false;
        }
        if (hasScheduleFilter) {
          // Validar sobre el MISMO bloque de horario (día + hora vigente hoy + franja + hora exacta)
          final matchesSchedule = activity.grupos.any(
            (g) => g.equipos.any(
              (eq) => eq.horarios.any(
                (h) => _scheduleMatchesCriteria(
                  h,
                  onlyToday: onlyToday,
                  todayWeekday: todayWeekday,
                  nowHm: nowHm,
                  weekdays: weekdays,
                  timeSlot: timeSlot,
                  selectedHours: selectedHours,
                ),
              ),
            ),
          );
          if (!matchesSchedule) return false;
        }
        if (audience != null && !_matchesAudience(activity, audience)) {
          return false;
        }
        if (normQuery.isNotEmpty) {
          final matchName = _normalizeSearch(activity.nombre).contains(normQuery);
          final matchProf = activity.grupos.any((g) => g.equipos.any((eq) =>
              eq.horarios.any((h) =>
                  _normalizeSearch(h.profesorName).contains(normQuery))));

          // Si el texto buscado coincide con el nombre de una disciplina (ej. "Spinning", "Yoga"),
          // NO arrastrar otras actividades solo porque se imparten en un salón con ese nombre
          // (ej. Barre en "Salón de Spinning"). Si el usuario busca un salón/sede (ej. "Alberca", "Salón"),
          // sí permitir coincidencia por área o club.
          if (anyNameMatchesQuery) {
            if (!matchName && !matchProf) return false;
          } else {
            final matchDesc =
                _normalizeSearch(activity.descripcion).contains(normQuery);
            final matchClub =
                _normalizeSearch(activity.clubName).contains(normQuery);
            final matchArea = activity.grupos.any((g) => g.equipos.any((eq) =>
                eq.horarios.any((h) =>
                    _normalizeSearch(h.areaName).contains(normQuery) ||
                    _normalizeSearch(h.lugar).contains(normQuery))));
            if (!matchName && !matchProf && !matchDesc && !matchClub && !matchArea) {
              return false;
            }
          }
        }
      }
      return true;
    }).toList();
  }

  List<ClinicModel> _applyClinicFilters(
    List<ClinicModel> clinics, {
    required Set<int> weekdays,
    String? timeSlot,
    required Set<int> selectedHours,
    String? audience,
    String? club,
    required bool onlyToday,
    required bool onlyFavorites,
    required Set<int> favoriteClinicIds,
    required String query,
    required dynamic profile,
  }) {
    if (widget.isSubscribed) return const [];
    final now = DateTime.now();
    final todayWeekday = now.weekday;
    final nowHm = _currentHm(now);
    final todayStr = _todayYmd(now);
    final normQuery = _normalizeSearch(query);

    return clinics.where((clinic) {
      final normalizedClubId =
          (clinic.clubId == 9 || clinic.clubId == 30) ? 2 : clinic.clubId;
      final bool hasClubAccess = profile == null ||
          profile.clubAccess.isEmpty ||
          profile.clubAccess.contains(normalizedClubId);
      if (!hasClubAccess) return false;

      if (clinic.weekdays.isEmpty && clinic.daysOfWeek.trim().isEmpty) {
        return false;
      }

      if (onlyFavorites && !favoriteClinicIds.contains(clinic.id)) {
        return false;
      }

      if (club != null) {
        final cleanClub =
            clinic.clubName.replaceAll('Centro Libanés - ', '').trim();
        if (cleanClub.toLowerCase() != club.toLowerCase()) return false;
      }

      if (onlyToday) {
        if (clinic.endDate.trim().length >= 10 &&
            clinic.endDate.trim().substring(0, 10).compareTo(todayStr) < 0) {
          return false;
        }
        if (!clinic.weekdays.contains(todayWeekday)) return false;
        final endHm = clinic.endTime.length >= 5
            ? clinic.endTime.substring(0, 5)
            : '23:59';
        if (nowHm.compareTo(endHm) >= 0) return false;
      }

      if (weekdays.isNotEmpty && !clinic.weekdays.any(weekdays.contains)) {
        return false;
      }

      final hour = clinic.startHour;
      if (timeSlot != null) {
        if (hour == null) return false;
        if (timeSlot == 'Mañana' && hour >= 12) return false;
        if (timeSlot == 'Tarde' && (hour < 12 || hour >= 18)) return false;
        if (timeSlot == 'Noche' && hour < 18) return false;
      }

      if (selectedHours.isNotEmpty) {
        if (hour == null || !selectedHours.contains(hour)) return false;
      }

      if (audience != null && !_clinicMatchesAudience(clinic, audience)) {
        return false;
      }

      if (normQuery.isNotEmpty) {
        final matchName = _normalizeSearch(clinic.name).contains(normQuery) ||
            _normalizeSearch(clinic.activityName).contains(normQuery) ||
            'clinicas'.contains(normQuery);
        final matchProf =
            _normalizeSearch(clinic.instructorName).contains(normQuery);
        final matchDesc =
            _normalizeSearch(clinic.description).contains(normQuery);
        final matchClub =
            _normalizeSearch(clinic.clubName).contains(normQuery);
        final matchArea =
            _normalizeSearch(clinic.areaName).contains(normQuery) ||
                _normalizeSearch(clinic.venueDetails).contains(normQuery);
        if (!matchName &&
            !matchProf &&
            !matchDesc &&
            !matchClub &&
            !matchArea) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  String _sheetResultsButtonLabel(int actCount, int cliCount) {
    if (_catalogType == 'clinics') {
      return 'Ver $cliCount ${cliCount == 1 ? "clínica" : "clínicas"}';
    }
    if (_catalogType == 'activities' || cliCount == 0) {
      return 'Ver $actCount ${actCount == 1 ? "actividad" : "actividades"}';
    }
    final total = actCount + cliCount;
    return 'Ver $total ${total == 1 ? "resultado" : "resultados"}';
  }

  void _showFilterBottomSheet(
    BuildContext context,
    List<ActivityModel> activities,
    List<ClinicModel> clinics,
    dynamic profile,
    Set<int> favoriteIds,
    Set<int> favoriteClinicIds,
  ) {
    final clubSet = <String>{
      ...activities
          .map((a) => a.clubName?.replaceAll('Centro Libanés - ', '').trim())
          .whereType<String>()
          .where((c) => c.isNotEmpty && c != 'Centro Libanés'),
      ...clinics
          .map((c) => c.clubName.replaceAll('Centro Libanés - ', '').trim())
          .where((c) => c.isNotEmpty && c != 'Centro Libanés'),
    };
    final clubs = clubSet.isEmpty ? <String>['Hermes', 'Glaciar'] : clubSet.toList();

    const dayOptions = <MapEntry<int, String>>[
      MapEntry(1, 'Lun'),
      MapEntry(2, 'Mar'),
      MapEntry(3, 'Mié'),
      MapEntry(4, 'Jue'),
      MapEntry(5, 'Vie'),
      MapEntry(6, 'Sáb'),
      MapEntry(7, 'Dom'),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;
            final cl = ctx.clColors;
            final tt = Theme.of(ctx).textTheme;
            final maxSheetHeight = MediaQuery.of(ctx).size.height * 0.78;
            final availableHours = _collectAvailableHours(
              activities,
              clinics: clinics,
              catalogType: _catalogType,
            );

            final matchingActCount = _catalogType == 'clinics'
                ? 0
                : _applyFilters(
                    activities,
                    weekdays: _selectedWeekdays,
                    timeSlot: _selectedTimeSlot,
                    selectedHours: _selectedHours,
                    audience: _selectedAudience,
                    club: _selectedClub,
                    onlyToday: _onlyToday,
                    onlyFavorites: _onlyFavorites,
                    favoriteIds: favoriteIds,
                    query: _searchQuery,
                    profile: profile,
                  ).length;
            final matchingCliCount = _catalogType == 'activities'
                ? 0
                : _applyClinicFilters(
                    clinics,
                    weekdays: _selectedWeekdays,
                    timeSlot: _selectedTimeSlot,
                    selectedHours: _selectedHours,
                    audience: _selectedAudience,
                    club: _selectedClub,
                    onlyToday: _onlyToday,
                    onlyFavorites: _onlyFavorites,
                    favoriteClinicIds: favoriteClinicIds,
                    query: _searchQuery,
                    profile: profile,
                  ).length;

            return ClSwipeDownDismissible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxSheetHeight),
                child: Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(ClTokens.radiusExtraLarge),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Encabezado fijo con manija, Limpiar y botón Cerrar (✕)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          ClTokens.space7,
                          ClTokens.space4,
                          ClTokens.space5,
                          ClTokens.space3,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Center(
                              child: Container(
                                width: 36,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: cs.outlineVariant,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: ClTokens.space4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Filtros',
                                    style: tt.headlineSmall
                                        ?.copyWith(color: cs.onSurface),
                                  ),
                                ),
                                if (_hasAnyFilter)
                                  TextButton(
                                    onPressed: () {
                                      _resetFilters();
                                      setSheetState(() {});
                                    },
                                    child: Text(
                                      'Limpiar',
                                      style: tt.labelLarge
                                          ?.copyWith(color: cl.accent),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'Cerrar',
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Divider(color: cs.outlineVariant, height: 1),
                      // Contenido desplazable con cada bloque de filtros compacto
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            ClTokens.space7,
                            ClTokens.space5,
                            ClTokens.space7,
                            ClTokens.space5,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 0. TIPO (Todas / Actividades / Clínicas)
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TIPO',
                                      style: ctx.clType.eyebrow
                                          .copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: ClTokens.space2),
                                    Wrap(
                                      spacing: ClTokens.space2,
                                      runSpacing: ClTokens.space2,
                                      children: const [
                                        MapEntry('all', 'Todas'),
                                        MapEntry('activities', 'Actividades'),
                                        MapEntry('clinics', 'Clínicas'),
                                      ].map((opt) {
                                        final selected =
                                            _catalogType == opt.key;
                                        return ClFilterChip(
                                          label: opt.value,
                                          selected: selected,
                                          onTap: () {
                                            setState(
                                                () => _catalogType = opt.key);
                                            setSheetState(() {});
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: ClTokens.space5),
                              // 1. DÍA
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'DÍA',
                                      style: ctx.clType.eyebrow
                                          .copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: ClTokens.space2),
                                    Wrap(
                                      spacing: ClTokens.space2,
                                      runSpacing: ClTokens.space2,
                                      children: dayOptions.map((d) {
                                        final selected =
                                            _selectedWeekdays.contains(d.key);
                                        return ClFilterChip(
                                          label: d.value,
                                          selected: selected,
                                          onTap: () {
                                            setState(() {
                                              if (selected) {
                                                _selectedWeekdays.remove(d.key);
                                              } else {
                                                _selectedWeekdays.add(d.key);
                                              }
                                            });
                                            setSheetState(() {});
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              // 2. HORARIO
                              const SizedBox(height: ClTokens.space5),
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'HORARIO',
                                      style: ctx.clType.eyebrow
                                          .copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: ClTokens.space2),
                                    Wrap(
                                      spacing: ClTokens.space2,
                                      runSpacing: ClTokens.space2,
                                      children: ['Mañana', 'Tarde', 'Noche']
                                          .map((slot) {
                                        final selected =
                                            _selectedTimeSlot == slot;
                                        return ClFilterChip(
                                          label: slot,
                                          selected: selected,
                                          onTap: () {
                                            setState(() => _selectedTimeSlot =
                                                selected ? null : slot);
                                            setSheetState(() {});
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              // 2.B POR HORA (Cuadrícula compacta 4 columnas)
                              const SizedBox(height: ClTokens.space5),
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'POR HORA',
                                          style: ctx.clType.eyebrow.copyWith(
                                              color: cs.onSurfaceVariant),
                                        ),
                                        if (_selectedHours.isNotEmpty)
                                          GestureDetector(
                                            onTap: () {
                                              setState(
                                                  () => _selectedHours.clear());
                                              setSheetState(() {});
                                            },
                                            child: Text(
                                              'Quitar horas',
                                              style: tt.labelSmall
                                                  ?.copyWith(color: cl.accent),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: ClTokens.space2),
                                    _buildCompactHoursGrid(
                                      ctx,
                                      availableHours: availableHours,
                                      onToggleHour: (hour) {
                                        setState(() {
                                          if (_selectedHours.contains(hour)) {
                                            _selectedHours.remove(hour);
                                          } else {
                                            _selectedHours.add(hour);
                                          }
                                        });
                                        setSheetState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              // 3. PARA
                              const SizedBox(height: ClTokens.space5),
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PARA',
                                      style: ctx.clType.eyebrow
                                          .copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: ClTokens.space2),
                                    Wrap(
                                      spacing: ClTokens.space2,
                                      runSpacing: ClTokens.space2,
                                      children: ['Adultos', 'Niños', '60 y más']
                                          .map((audience) {
                                        final selected =
                                            _selectedAudience == audience;
                                        return ClFilterChip(
                                          label: audience,
                                          selected: selected,
                                          onTap: () {
                                            setState(() => _selectedAudience =
                                                selected ? null : audience);
                                            setSheetState(() {});
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              // 4. UNIDAD
                              const SizedBox(height: ClTokens.space5),
                              SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'UNIDAD',
                                      style: ctx.clType.eyebrow
                                          .copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    const SizedBox(height: ClTokens.space2),
                                    Wrap(
                                      spacing: ClTokens.space2,
                                      runSpacing: ClTokens.space2,
                                      children: clubs.map((club) {
                                        final selected = _selectedClub == club;
                                        return ClFilterChip(
                                          label: club,
                                          selected: selected,
                                          onTap: () {
                                            setState(() => _selectedClub =
                                                selected ? null : club);
                                            setSheetState(() {});
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Pie fijo siempre visible para aplicar / cerrar sin hacer scroll
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          ClTokens.space7,
                          ClTokens.space3,
                          ClTokens.space7,
                          MediaQuery.of(ctx).viewInsets.bottom +
                              ClTokens.space4,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          border: Border(
                            top: BorderSide(color: cs.outlineVariant),
                          ),
                        ),
                        child: SizedBox(
                          height: ClTokens.buttonHeight,
                          child: FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: Text(
                              _sheetResultsButtonLabel(
                                matchingActCount,
                                matchingCliCount,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCompactHoursGrid(
    BuildContext context, {
    required List<int> availableHours,
    required ValueChanged<int> onToggleHour,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (ctx, constraints) {
        const cols = 4;
        const gap = 8.0;
        final cellWidth =
            ((constraints.maxWidth - (gap * (cols - 1))) / cols).clamp(64.0, 160.0);

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: availableHours.map((hour) {
            final selected = _selectedHours.contains(hour);
            return SizedBox(
              width: cellWidth,
              height: 40,
              child: Material(
                color: selected ? cs.primary : cs.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                  side: selected
                      ? BorderSide.none
                      : BorderSide(color: cs.outlineVariant),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                  onTap: () => onToggleHour(hour),
                  child: Center(
                    child: Text(
                      _formatHourChip(hour),
                      style: tt.labelMedium?.copyWith(
                        color: selected ? cs.onPrimary : cs.onSurface,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  void _showHourPickerSheet(
    BuildContext context,
    List<ActivityModel> activities,
    List<ClinicModel> clinics,
    dynamic profile,
    Set<int> favoriteIds,
    Set<int> favoriteClinicIds,
  ) {
    final availableHours = _collectAvailableHours(
      activities,
      clinics: clinics,
      catalogType: _catalogType,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;
            final cl = ctx.clColors;
            final tt = Theme.of(ctx).textTheme;
            final maxSheetHeight = MediaQuery.of(ctx).size.height * 0.72;

            final matchingActCount = _catalogType == 'clinics'
                ? 0
                : _applyFilters(
                    activities,
                    weekdays: _selectedWeekdays,
                    timeSlot: _selectedTimeSlot,
                    selectedHours: _selectedHours,
                    audience: _selectedAudience,
                    club: _selectedClub,
                    onlyToday: _onlyToday,
                    onlyFavorites: _onlyFavorites,
                    favoriteIds: favoriteIds,
                    query: _searchQuery,
                    profile: profile,
                  ).length;
            final matchingCliCount = _catalogType == 'activities'
                ? 0
                : _applyClinicFilters(
                    clinics,
                    weekdays: _selectedWeekdays,
                    timeSlot: _selectedTimeSlot,
                    selectedHours: _selectedHours,
                    audience: _selectedAudience,
                    club: _selectedClub,
                    onlyToday: _onlyToday,
                    onlyFavorites: _onlyFavorites,
                    favoriteClinicIds: favoriteClinicIds,
                    query: _searchQuery,
                    profile: profile,
                  ).length;

            return ClSwipeDownDismissible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxSheetHeight),
                child: Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(ClTokens.radiusExtraLarge),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Encabezado fijo con manija de arrastre, Limpiar y botón Cerrar (✕)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          ClTokens.space7,
                          ClTokens.space4,
                          ClTokens.space5,
                          ClTokens.space3,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Center(
                              child: Container(
                                width: 36,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: cs.outlineVariant,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: ClTokens.space4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Filtrar por hora',
                                    style: tt.headlineSmall
                                        ?.copyWith(color: cs.onSurface),
                                  ),
                                ),
                                if (_selectedHours.isNotEmpty)
                                  TextButton(
                                    onPressed: () {
                                      setState(() => _selectedHours.clear());
                                      setSheetState(() {});
                                    },
                                    child: Text(
                                      'Limpiar',
                                      style: tt.labelLarge
                                          ?.copyWith(color: cl.accent),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'Cerrar',
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Selecciona una o varias horas de inicio (ej. 08:00 incluye 08:30).',
                              style: tt.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Divider(color: cs.outlineVariant, height: 1),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            ClTokens.space7,
                            ClTokens.space5,
                            ClTokens.space7,
                            ClTokens.space5,
                          ),
                          child: _buildCompactHoursGrid(
                            ctx,
                            availableHours: availableHours,
                            onToggleHour: (hour) {
                              setState(() {
                                if (_selectedHours.contains(hour)) {
                                  _selectedHours.remove(hour);
                                } else {
                                  _selectedHours.add(hour);
                                }
                              });
                              setSheetState(() {});
                            },
                          ),
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          ClTokens.space7,
                          ClTokens.space3,
                          ClTokens.space7,
                          MediaQuery.of(ctx).viewInsets.bottom +
                              ClTokens.space4,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          border: Border(
                            top: BorderSide(color: cs.outlineVariant),
                          ),
                        ),
                        child: SizedBox(
                          height: ClTokens.buttonHeight,
                          child: FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: Text(
                              _sheetResultsButtonLabel(
                                matchingActCount,
                                matchingCliCount,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ),
            );
          },
        );
      },
    );
  }

  String _selectedHoursLabel() {
    if (_selectedHours.isEmpty) return 'Hora';
    final sorted = _selectedHours.toList()..sort();
    if (sorted.length == 1) return _formatHourChip(sorted.first);
    if (sorted.length == 2) {
      return '${_formatHourChip(sorted[0])}, ${_formatHourChip(sorted[1])}';
    }
    return 'Hora · ${sorted.length}';
  }

  String _buildSummaryMeta(int actCount, int cliCount) {
    final parts = <String>[];
    if (_catalogType == 'clinics') {
      parts.add('$cliCount ${cliCount == 1 ? "clínica" : "clínicas"}');
    } else if (_catalogType == 'activities' || cliCount == 0) {
      parts.add('$actCount ${actCount == 1 ? "actividad" : "actividades"}');
    } else if (actCount == 0) {
      parts.add('$cliCount ${cliCount == 1 ? "clínica" : "clínicas"}');
    } else {
      parts.add('$actCount ${actCount == 1 ? "actividad" : "actividades"}');
      parts.add('$cliCount ${cliCount == 1 ? "clínica" : "clínicas"}');
    }
    if (_onlyFavorites) parts.add('Favoritas');
    if (_onlyToday) parts.add('Hoy');
    if (_selectedHours.isNotEmpty) {
      final sorted = _selectedHours.toList()..sort();
      parts.add(sorted.map(_formatHourChip).join(', '));
    }
    if (_selectedAudience != null) parts.add(_selectedAudience!);
    if (_selectedTimeSlot != null) parts.add(_selectedTimeSlot!);
    if (_selectedClub != null) parts.add(_selectedClub!);
    return parts.join(' · ');
  }

  Widget _buildClinicPhotoTile(
    BuildContext context, {
    required ClinicModel clinic,
    required double tileHeight,
    required int targetCacheWidth,
    required bool isFav,
    required bool isEnrolledWithPass,
    required bool hasEnrollPermission,
  }) {
    late ClStatusBadge badge;
    if (isEnrolledWithPass) {
      badge = const ClStatusBadge(
        label: 'Inscrita · Pase QR',
        variant: ClBadgeVariant.success,
        icon: Icons.qr_code_2_rounded,
      );
    } else if (clinic.isFull) {
      badge = const ClStatusBadge(
        label: 'Sin lugares',
        variant: ClBadgeVariant.error,
      );
    } else if (clinic.cupoDisponible <= 4) {
      badge = ClStatusBadge(
        label: clinic.cupoDisponible == 1
            ? 'Queda 1 lugar'
            : 'Quedan ${clinic.cupoDisponible} lugares',
        variant: ClBadgeVariant.warning,
      );
    } else {
      badge = const ClStatusBadge(
        label: 'Con lugares',
        variant: ClBadgeVariant.success,
      );
    }

    final cleanTitle = ClFormatters.activityName(clinic.name);
    final categoryPill = 'Clínica · C${clinic.currentCycle}';
    final tileSubtitle = _buildClinicTileSubtitle(clinic);
    final resolvedBanner = ApiEndpoints.resolveMediaUrl(clinic.bannerUrl);

    return ClPhotoTile(
      key: ValueKey('cli_tile_${clinic.id}'),
      height: tileHeight,
      title: cleanTitle,
      subtitle: tileSubtitle,
      categoryPill: categoryPill,
      bottomBadge: badge,
      isFavorite: isFav,
      onFavoriteTap: () =>
          ref.read(favoriteClinicIdsProvider.notifier).toggle(clinic.id),
      image: clCachedImageProvider(
        resolvedBanner,
        cacheWidth: targetCacheWidth,
      ),
      onTap: () {
        if (!widget.isSubscribed && hasEnrollPermission) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ClinicSubscriptionView(clinic: clinic),
            ),
          );
        }
      },
    );
  }

  List<Widget> _buildCatalogEntriesSlivers({
    required BuildContext context,
    required List<_CatalogEntry> entries,
    required int actCount,
    required int cliCount,
    required int cols,
    required double tileHeight,
    required int targetCacheWidth,
    required Set<int> favoriteIds,
    required Set<int> favoriteClinicIds,
    required Set<int> enrolledClinicIds,
    required bool hasEnrollPermission,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    if (entries.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: ClTokens.marginCompact,
          ),
          sliver: SliverToBoxAdapter(
            child: ClCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sin resultados con estos filtros',
                    style: tt.titleSmall?.copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Limpia los filtros o busca con otro nombre.',
                    style: tt.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: ClTokens.space4),
                  SizedBox(
                    height: ClTokens.buttonHeightCompact,
                    child: OutlinedButton(
                      onPressed: _resetFilters,
                      child: Text(
                        _catalogType == 'clinics'
                            ? 'Ver todo el catálogo'
                            : 'Ver todas las actividades',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: ClTokens.marginCompact,
        ),
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: ClTokens.space4),
            child: Text(
              _buildSummaryMeta(actCount, cliCount),
              style: tt.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: ClTokens.marginCompact,
        ),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: ClTokens.gutter,
            crossAxisSpacing: ClTokens.gutter,
            mainAxisExtent: tileHeight,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final entry = entries[index];
              if (entry.isClinic) {
                final clinic = entry.clinic!;
                return _buildClinicPhotoTile(
                  context,
                  clinic: clinic,
                  tileHeight: tileHeight,
                  targetCacheWidth: targetCacheWidth,
                  isFav: favoriteClinicIds.contains(clinic.id),
                  isEnrolledWithPass: enrolledClinicIds.contains(clinic.id),
                  hasEnrollPermission: hasEnrollPermission,
                );
              }

              final activity = entry.activity!;
              final int? spots = activity.grupos.isEmpty
                  ? null
                  : activity.grupos.any((g) => !g.tieneCupo)
                      ? null
                      : activity.grupos.fold<int>(
                          0,
                          (int s, g) => s + (g.cupoDisponible ?? 0),
                        );
              final bool isFull = spots == 0;

              late ClStatusBadge badge;
              if (widget.isSubscribed) {
                badge = const ClStatusBadge(
                  label: 'Inscrita',
                  variant: ClBadgeVariant.success,
                );
              } else if (isFull) {
                badge = const ClStatusBadge(
                  label: 'Sin lugares',
                  variant: ClBadgeVariant.error,
                );
              } else if (spots != null && spots <= 4) {
                badge = ClStatusBadge(
                  label: spots == 1
                      ? 'Queda 1 lugar'
                      : 'Quedan $spots lugares',
                  variant: ClBadgeVariant.warning,
                );
              } else {
                badge = const ClStatusBadge(
                  label: 'Con lugares',
                  variant: ClBadgeVariant.success,
                );
              }

              final cleanTitle = ClFormatters.activityName(
                activity.nombre,
              );
              final categoryPill = _shortCategoryPill(activity);
              final tileSubtitle = _buildTileSubtitle(activity);
              final resolvedBanner = ApiEndpoints.resolveMediaUrl(
                activity.bannerUrl,
              );
              final isFav = favoriteIds.contains(activity.id);

              return ClPhotoTile(
                key: ValueKey('act_tile_${activity.id}'),
                height: tileHeight,
                title: cleanTitle,
                subtitle: tileSubtitle,
                categoryPill: categoryPill,
                bottomBadge: badge,
                isFavorite: isFav,
                onFavoriteTap: () => ref
                    .read(favoriteActivityIdsProvider.notifier)
                    .toggle(activity.id),
                image: clCachedImageProvider(
                  resolvedBanner,
                  cacheWidth: targetCacheWidth,
                ),
                onTap: () {
                  if (!widget.isSubscribed && hasEnrollPermission) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ActivitySubscriptionView(
                          activity: activity,
                        ),
                      ),
                    );
                  }
                },
              );
            },
            childCount: entries.length,
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildSkeletonSliver() {
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: ClTokens.marginCompact,
        ),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ClSkeletonBox(width: 140, height: 14, radius: 6),
              const SizedBox(height: ClTokens.space4),
              Row(
                children: [
                  Expanded(child: _buildActivityTileSkeleton()),
                  const SizedBox(width: ClTokens.gutter),
                  Expanded(child: _buildActivityTileSkeleton()),
                ],
              ),
              const SizedBox(height: ClTokens.gutter),
              Row(
                children: [
                  Expanded(child: _buildActivityTileSkeleton()),
                  const SizedBox(width: ClTokens.gutter),
                  Expanded(child: _buildActivityTileSkeleton()),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final currentMember = ref.watch(authProvider);
    final hasEnrollPermission =
        currentMember?.hasPermission('activities.enroll') ?? false;
    final profile = ref.watch(profileProvider).valueOrNull;
    final asyncActivities = ref.watch(activitiesProvider);
    final favoriteIds = ref.watch(favoriteActivityIdsProvider);
    final asyncClinics = ref.watch(clinicsProvider);
    final favoriteClinicIds = ref.watch(favoriteClinicIdsProvider);
    final enrolledClinicIds = (ref.watch(familyAgendaProvider).valueOrNull ??
            const [])
        .where((it) =>
            it.isClinic &&
            it.clinicId != null &&
            it.qrToken != null &&
            it.qrToken!.isNotEmpty)
        .map((it) => it.clinicId!)
        .toSet();

    final content = ResponsiveContainer(
      padding: 0,
      child: LayoutBuilder(
        builder: (context, outerConstraints) {
          final innerWidth =
              (outerConstraints.maxWidth - (ClTokens.marginCompact * 2))
                  .clamp(200.0, double.infinity);
          final cols = innerWidth >= 700 ? 3 : 2;
          final itemWidth =
              (innerWidth - (ClTokens.gutter * (cols - 1))) / cols;
          final tileHeight = (itemWidth * 1.38).clamp(228.0, 264.0);
          final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
          final targetCacheWidth = (itemWidth * dpr).round().clamp(320, 768);

          final rawActivities =
              asyncActivities.valueOrNull ?? const <ActivityModel>[];
          final rawClinics = asyncClinics.valueOrNull ?? const <ClinicModel>[];

          final List<ActivityModel>? filteredActivities =
              asyncActivities.maybeWhen(
            data: (activities) => _applyFilters(
              activities,
              weekdays: _selectedWeekdays,
              timeSlot: _selectedTimeSlot,
              selectedHours: _selectedHours,
              audience: _selectedAudience,
              club: _selectedClub,
              onlyToday: _onlyToday,
              onlyFavorites: _onlyFavorites,
              favoriteIds: favoriteIds,
              query: _searchQuery,
              profile: profile,
            ),
            orElse: () => null,
          );

          final List<ClinicModel>? filteredClinics = asyncClinics.maybeWhen(
            data: (clinics) => _applyClinicFilters(
              clinics,
              weekdays: _selectedWeekdays,
              timeSlot: _selectedTimeSlot,
              selectedHours: _selectedHours,
              audience: _selectedAudience,
              club: _selectedClub,
              onlyToday: _onlyToday,
              onlyFavorites: _onlyFavorites,
              favoriteClinicIds: favoriteClinicIds,
              query: _searchQuery,
              profile: profile,
            ),
            orElse: () => null,
          );

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            cacheExtent: 680,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.useLayout && !widget.isSubscribed) ...[
                      const SizedBox(height: ClTokens.space2),
                      // En 3.1 Catálogo, la barra principal lleva el logotipo y Mi Carnet QR
                      ClMainTopBar(
                        onCarnetTap: () => _openCarnet(context),
                        extraActions: [
                          ClIconButton(
                            icon: Icons.event_note_rounded,
                            semanticLabel: 'Mis clases',
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const MisClasesScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: ClTokens.space2),
                        ],
                      ),
                    ] else if (widget.isSubscribed) ...[
                      const ClDetailTopBar(title: 'Mis actividades'),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ClTokens.marginCompact,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: ClTokens.space4),
                          Text(
                            widget.isSubscribed
                                ? 'Mis actividades'
                                : 'Todo el club, a tu ritmo',
                            style: tt.headlineLarge
                                ?.copyWith(color: cs.onSurface),
                          ),
                          if (!widget.isSubscribed) ...[
                            const SizedBox(height: ClTokens.space4),
                            // Selector de tipo aislado: Todas · Actividades · Clínicas
                            ClSegmentedControl<String>(
                              values: const ['all', 'activities', 'clinics'],
                              selected: _catalogType,
                              labelBuilder: (val) {
                                switch (val) {
                                  case 'activities':
                                    return 'Actividades';
                                  case 'clinics':
                                    return 'Clínicas';
                                  default:
                                    return 'Todas';
                                }
                              },
                              onChanged: (val) =>
                                  setState(() => _catalogType = val),
                            ),
                            const SizedBox(height: ClTokens.space3),
                            // Buscador en forma de píldora (3.1 Catálogo)
                            TextField(
                              controller: _searchController,
                              onChanged: (val) {
                                setState(() =>
                                    _searchQuery = val.trim().toLowerCase());
                              },
                              style:
                                  tt.bodyLarge?.copyWith(color: cs.onSurface),
                              decoration: InputDecoration(
                                hintText: _catalogType == 'clinics'
                                    ? 'Clínica, profesor o lugar'
                                    : 'Actividad, profesor o lugar',
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: cs.onSurfaceVariant,
                                ),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(
                                          Icons.close_rounded,
                                          color: cs.onSurfaceVariant,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      ClTokens.radiusFull),
                                  borderSide:
                                      BorderSide(color: cs.outlineVariant),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      ClTokens.radiusFull),
                                  borderSide:
                                      BorderSide(color: cs.outlineVariant),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      ClTokens.radiusFull),
                                  borderSide:
                                      BorderSide(color: cs.primary, width: 2),
                                ),
                              ),
                            ),
                            const SizedBox(height: ClTokens.space3),
                            // Píldoras rápidas del riel superior tal como en 3.1 Catálogo
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ClFilterChip(
                                    label: 'Hoy',
                                    selected: _onlyToday,
                                    onTap: () => setState(
                                        () => _onlyToday = !_onlyToday),
                                  ),
                                  const SizedBox(width: ClTokens.space3),
                                  ClFilterChip(
                                    label: _selectedHoursLabel(),
                                    icon: Icons.schedule_rounded,
                                    selected: _selectedHours.isNotEmpty,
                                    onTap: () => _showHourPickerSheet(
                                      context,
                                      rawActivities,
                                      rawClinics,
                                      profile,
                                      favoriteIds,
                                      favoriteClinicIds,
                                    ),
                                  ),
                                  const SizedBox(width: ClTokens.space3),
                                  ClFilterChip(
                                    label: _sheetFilterCount > 0
                                        ? 'Filtros · $_sheetFilterCount'
                                        : 'Filtros',
                                    icon: Icons.tune_rounded,
                                    selected: _sheetFilterCount > 0,
                                    onTap: () => _showFilterBottomSheet(
                                      context,
                                      rawActivities,
                                      rawClinics,
                                      profile,
                                      favoriteIds,
                                      favoriteClinicIds,
                                    ),
                                  ),
                                  const SizedBox(width: ClTokens.space3),
                                  ClFilterChip(
                                    label: 'Hermes',
                                    selected: _selectedClub == 'Hermes',
                                    onTap: () => setState(() => _selectedClub =
                                        _selectedClub == 'Hermes'
                                            ? null
                                            : 'Hermes'),
                                  ),
                                  const SizedBox(width: ClTokens.space3),
                                  ClFilterChip(
                                    label: 'Glaciar',
                                    selected: _selectedClub == 'Glaciar',
                                    onTap: () => setState(() => _selectedClub =
                                        _selectedClub == 'Glaciar'
                                            ? null
                                            : 'Glaciar'),
                                  ),
                                  if (favoriteIds.isNotEmpty ||
                                      favoriteClinicIds.isNotEmpty ||
                                      _onlyFavorites) ...[
                                    const SizedBox(width: ClTokens.space3),
                                    ClFilterChip(
                                      label: 'Favoritas',
                                      icon: _onlyFavorites
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      selected: _onlyFavorites,
                                      onTap: () => setState(() =>
                                          _onlyFavorites = !_onlyFavorites),
                                    ),
                                  ],
                                  if (_hasAnyFilter) ...[
                                    const SizedBox(width: ClTokens.space3),
                                    ClFilterChip(
                                      label: 'Limpiar',
                                      icon: Icons.restart_alt_rounded,
                                      selected: false,
                                      onTap: _resetFilters,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: ClTokens.space4),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ...(!widget.isSubscribed && _catalogType == 'clinics'
                  ? asyncClinics.when<List<Widget>>(
                      loading: _buildSkeletonSliver,
                      error: (err, _) => [
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ClTokens.marginCompact,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: ClBanner(
                              title: 'No pudimos cargar las clínicas',
                              message:
                                  'Revisa tu conexión e intenta de nuevo.',
                              variant: ClBannerVariant.error,
                              actionLabel: 'Intentar de nuevo',
                              onAction: () => ref.invalidate(clinicsProvider),
                            ),
                          ),
                        ),
                      ],
                      data: (_) {
                        final cliList =
                            filteredClinics ?? const <ClinicModel>[];
                        return _buildCatalogEntriesSlivers(
                          context: context,
                          entries:
                              cliList.map(_CatalogEntry.clinic).toList(),
                          actCount: 0,
                          cliCount: cliList.length,
                          cols: cols,
                          tileHeight: tileHeight,
                          targetCacheWidth: targetCacheWidth,
                          favoriteIds: favoriteIds,
                          favoriteClinicIds: favoriteClinicIds,
                          enrolledClinicIds: enrolledClinicIds,
                          hasEnrollPermission: hasEnrollPermission,
                        );
                      },
                    )
                  : asyncActivities.when<List<Widget>>(
                      loading: _buildSkeletonSliver,
                      error: (err, _) => [
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ClTokens.marginCompact,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: ClBanner(
                              title: 'No pudimos cargar las actividades',
                              message:
                                  'Revisa tu conexión e intenta de nuevo.',
                              variant: ClBannerVariant.error,
                              actionLabel: 'Intentar de nuevo',
                              onAction: () =>
                                  ref.invalidate(activitiesProvider),
                            ),
                          ),
                        ),
                      ],
                      data: (_) {
                        final actList =
                            filteredActivities ?? const <ActivityModel>[];
                        final cliList = (!widget.isSubscribed &&
                                _catalogType == 'all')
                            ? (filteredClinics ?? const <ClinicModel>[])
                            : const <ClinicModel>[];
                        final entries = <_CatalogEntry>[
                          ...actList.map(_CatalogEntry.activity),
                          ...cliList.map(_CatalogEntry.clinic),
                        ];
                        return _buildCatalogEntriesSlivers(
                          context: context,
                          entries: entries,
                          actCount: actList.length,
                          cliCount: cliList.length,
                          cols: cols,
                          tileHeight: tileHeight,
                          targetCacheWidth: targetCacheWidth,
                          favoriteIds: favoriteIds,
                          favoriteClinicIds: favoriteClinicIds,
                          enrolledClinicIds: enrolledClinicIds,
                          hasEnrollPermission: hasEnrollPermission,
                        );
                      },
                    )),
              const SliverToBoxAdapter(
                child: SizedBox(height: ClTokens.bottomBarClearance),
              ),
            ],
          );
        },
      ),
    );

    if (!widget.useLayout) return content;

    return MainLayout(
      activeIndex: 1,
      child: content,
    );
  }

  Widget _buildActivityTileSkeleton() {
    return const ClSkeletonCard(
      height: 236,
      padding: EdgeInsets.all(ClTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ClSkeletonBox(width: 68, height: 22, radius: ClTokens.radiusFull),
              ClSkeletonBox(width: 30, height: 30, radius: ClTokens.radiusFull),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClSkeletonBox(width: 132, height: 16, radius: 7),
              SizedBox(height: 6),
              ClSkeletonBox(width: 108, height: 12, radius: 6),
              SizedBox(height: 4),
              ClSkeletonBox(width: 92, height: 12, radius: 6),
              SizedBox(height: 10),
              ClSkeletonBox(width: 88, height: 24, radius: 8),
            ],
          ),
        ],
      ),
    );
  }
}
