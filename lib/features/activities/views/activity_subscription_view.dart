import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:app_arzsuite/core/network/api_endpoints.dart';
import 'package:app_arzsuite/core/providers/api_client_notifier.dart';
import 'package:app_arzsuite/core/providers/auth_provider.dart';
import 'package:app_arzsuite/core/providers/karlopay_cards_provider.dart';
import 'package:app_arzsuite/core/providers/terms_provider.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/utils/cl_cached_image.dart';
import 'package:app_arzsuite/core/utils/cl_formatters.dart';
import 'package:app_arzsuite/core/widgets/cl_backdrop.dart';
import 'package:app_arzsuite/core/widgets/cl_components.dart';
import 'package:app_arzsuite/core/widgets/responsive_container.dart';
import 'package:app_arzsuite/core/widgets/terms_conditions_view.dart';
import 'package:app_arzsuite/core/widgets/toast_alerts.dart';
import 'package:app_arzsuite/features/activities/models/activity_model.dart';
import 'package:app_arzsuite/features/activities/providers/activities_provider.dart';
import 'package:app_arzsuite/features/activities/providers/family_agenda_provider.dart';
import 'package:app_arzsuite/features/home/views/home_view.dart';
import 'package:app_arzsuite/features/profile/providers/profile_provider.dart';

// =============================================================================
// RECORRIDO 03 · ACTIVIDADES (Pantallas 3.3 a 3.14 + 7.3 Error de inscripción)
// =============================================================================

/// Punto de entrada al tocar una actividad en el catálogo (Pantallas 3.3 y 3.7 de Hood):
/// - Portada `ClHeroCover` (`420 px`) con barra superior transparente (`←` y corazón `♡`).
/// - Tarjeta de metadatos (`ClCard` + `ClListItem`): Dónde, Edad/Público, Costo.
/// - Sección `HORARIOS · Elige un grupo / Elige un horario` con tarjetas seleccionables en borde `primary` de 2 px.
/// - Botón principal fijo abajo: `Inscribirme` (sin costo) o `Elegir mi lugar` / `Continuar` (con costo o mapa).
class ActivitySubscriptionView extends ConsumerStatefulWidget {
  final ActivityModel activity;
  const ActivitySubscriptionView({super.key, required this.activity});

  @override
  ConsumerState<ActivitySubscriptionView> createState() =>
      _ActivitySubscriptionViewState();
}

class _ActivitySubscriptionViewState
    extends ConsumerState<ActivitySubscriptionView> {
  String? _selectedScheduleKey; // "grupoId-equipoId-horarioId"
  DateTime? _selectedDate;
  String? _selectedProfessorFilter; // Nombre limpio del profesor (ej. "Laura Almazán")
  final ValueNotifier<double> _dayPageProgress = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _initDefaultSelection();
  }

  @override
  void dispose() {
    _dayPageProgress.dispose();
    super.dispose();
  }

  static String _nowHm(DateTime now) =>
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

  static bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Calcula los lugares ocupados en un horario para una fecha concreta `targetDate`
  /// usando `lugaresPorFecha` (tanto fechas exactas `YYYY-MM-DD` como rangos `start..end`).
  static List<String> _occupiedSeatsForDate(
    ActivityScheduleModel h,
    DateTime? targetDate,
  ) {
    if (targetDate == null) return h.lugaresOcupados;
    final targetKey = _ymd(targetDate);
    final occupied = <String>{};
    h.lugaresPorFecha.forEach((key, seats) {
      if (key == targetKey || key == 'permanente') {
        occupied.addAll(seats);
      } else if (key.contains('..')) {
        final parts = key.split('..');
        if (parts.length == 2) {
          final start = parts[0] == 'inicio' ? '0000-01-01' : parts[0];
          final end = parts[1];
          if (targetKey.compareTo(start) >= 0 && targetKey.compareTo(end) <= 0) {
            occupied.addAll(seats);
          }
        }
      }
    });
    return occupied.toList();
  }

  /// Calcula los lugares disponibles reales para la fecha seleccionada `selectedDate`.
  static int? _spotsAvailableForDate(
    ActivityGroupModel grupo,
    ActivityScheduleModel h,
    DateTime? selectedDate,
  ) {
    if (selectedDate == null) {
      return h.tieneCupo
          ? h.cupoDisponible
          : (grupo.tieneCupo ? grupo.cupoDisponible : null);
    }
    int? maxCap = h.tieneCupo && (h.cupoMaximo ?? 0) > 0 ? h.cupoMaximo : null;
    if (maxCap == null && h.plano != null) {
      final activeSeats = h.plano!.posiciones
          .where((p) => p.isActive && p.tipo == 'lugar')
          .length;
      if (activeSeats > 0) maxCap = activeSeats;
    }
    if (maxCap == null || maxCap <= 0) {
      return h.tieneCupo
          ? h.cupoDisponible
          : (grupo.tieneCupo ? grupo.cupoDisponible : null);
    }
    if (h.lugaresPorFecha.isNotEmpty || h.plano != null) {
      final occCount = _occupiedSeatsForDate(h, selectedDate).length;
      return (maxCap - occCount).clamp(0, maxCap);
    }
    return h.cupoDisponible;
  }

  void _initDefaultSelection() {
    final grupos = widget.activity.grupos;
    if (grupos.isEmpty) return;

    final upcomingDays = _computeUpcomingDays(grupos);
    if (upcomingDays.isNotEmpty) {
      final now = DateTime.now();
      // Preferir el primer día que tenga al menos un horario disponible (que no haya pasado ni esté lleno)
      DateTime chosenDay = upcomingDays.first;
      for (final cand in upcomingDays) {
        final candOpts = _buildSessionOptions(
          grupos,
          selectedDate: cand,
          now: now,
        );
        if (candOpts.any((o) => o.isSelectable)) {
          chosenDay = cand;
          break;
        }
      }
      _selectedDate = chosenDay;
    }

    final options = _buildSessionOptions(
      grupos,
      selectedDate: _selectedDate,
      now: DateTime.now(),
    );
    final firstOpen = options.where((o) => o.isSelectable).firstOrNull;
    if (firstOpen != null) {
      _selectedScheduleKey = firstOpen.key;
    }
  }

  /// Calcula los próximos 21 días calendario que tienen clases programadas en cualquiera
  /// de los grupos/profesores de la actividad para que el socio pueda deslizar libremente
  /// hacia la izquierda o derecha por los días disponibles.
  List<DateTime> _computeUpcomingDays(List<ActivityGroupModel> grupos) {
    final Set<int> weekdaysWithClasses = {};
    for (final g in grupos) {
      for (final eq in g.equipos) {
        for (final h in eq.horarios) {
          if (h.diaSemana >= 1 && h.diaSemana <= 7) {
            weekdaysWithClasses.add(h.diaSemana);
          }
        }
      }
    }
    if (weekdaysWithClasses.isEmpty) return [];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<DateTime> result = [];
    for (int i = 0; i < 21; i++) {
      final d = today.add(Duration(days: i));
      if (weekdaysWithClasses.contains(d.weekday)) {
        result.add(d);
      }
    }
    return result;
  }

  static String? _cleanActivityDescription(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    // Ignorar etiquetas heredadas de importación como "Área: Bienestar", "Area: Cultural", "Espacio: ..."
    final lower = trimmed.toLowerCase();
    if (RegExp(r'^(área|area|espacio)\s*:').hasMatch(lower)) {
      return null;
    }
    return trimmed;
  }

  static bool _groupHasAgeRestriction(ActivityGroupModel? g) =>
      g != null && (g.edadMin != null || g.edadMax != null);

  void _selectCalendarDay(
    DateTime picked,
    List<ActivityGroupModel> grupos,
  ) {
    setState(() {
      _selectedDate = picked;
      final opts = _buildSessionOptions(
        grupos,
        selectedDate: picked,
        now: DateTime.now(),
      );
      _selectedScheduleKey =
          opts.where((o) => o.isSelectable).firstOrNull?.key;
    });
  }

  Widget _buildSessionOptionCard(
    BuildContext context, {
    required _SessionOption opt,
    required bool isSelected,
    required String seatWord,
    required VoidCallback? onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDisabled = !opt.isSelectable;

    late ClStatusBadge statusBadge;
    if (opt.isPast) {
      statusBadge = const ClStatusBadge(
        label: 'Ya pasó',
        variant: ClBadgeVariant.neutral,
        icon: Icons.history_rounded,
      );
    } else if (opt.isFull) {
      statusBadge = const ClStatusBadge(
        label: 'Lleno',
        variant: ClBadgeVariant.error,
      );
    } else if (opt.tieneCupo && opt.spotsAvailable != null) {
      final n = opt.spotsAvailable!;
      final unitWord = opt.grupo.requiereSeleccionLugares
          ? (n == 1 ? seatWord : '${seatWord}s')
          : (n == 1 ? 'lugar' : 'lugares');
      statusBadge = ClStatusBadge(
        label: n <= 6 ? '$n $unitWord' : 'Con lugares',
        variant: n <= 4 ? ClBadgeVariant.warning : ClBadgeVariant.success,
      );
    } else {
      statusBadge = const ClStatusBadge(
        label: 'Con lugares',
        variant: ClBadgeVariant.success,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: ClTokens.space3),
      child: Opacity(
        opacity: opt.isPast ? 0.56 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: opt.isPast
                ? cs.surfaceContainerHighest.withValues(alpha: 0.45)
                : cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(
              ClTokens.radiusLargeIncreased,
            ),
            border: Border.all(
              color: isSelected ? cs.primary : cs.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: opt.isPast
                ? const []
                : ClTokens.elevationLevel1(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(
                ClTokens.radiusLargeIncreased,
              ),
              onTap: isDisabled ? null : onTap,
              child: Padding(
                padding: const EdgeInsets.all(ClTokens.space5),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt.title,
                            style: tt.titleSmall?.copyWith(
                              color: isDisabled
                                  ? cs.onSurface.withValues(alpha: 0.45)
                                  : cs.onSurface,
                            ),
                          ),
                          if (opt.subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              opt.subtitle,
                              style: tt.bodySmall?.copyWith(
                                color: isDisabled
                                    ? cs.onSurfaceVariant
                                        .withValues(alpha: 0.65)
                                    : cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: ClTokens.space3),
                    statusBadge,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<_SessionOption> _buildSessionOptions(
    List<ActivityGroupModel> grupos, {
    DateTime? selectedDate,
    DateTime? now,
  }) {
    final List<_SessionOption> list = [];
    final isTeamBlock = widget.activity.tipo == 'deporte_equipo';
    final refNow = now ?? DateTime.now();
    final nowHm = _nowHm(refNow);
    final isTodaySelected =
        selectedDate != null && _isSameCalendarDay(selectedDate, refNow);
    final weekdayFilter = selectedDate?.weekday;

    if (isTeamBlock) {
      for (final grupo in grupos) {
        for (final eq in grupo.equipos) {
          final daysSet = <int>{};
          String? startStr;
          String? endStr;
          String? prof;
          String? area;
          for (final h in eq.horarios) {
            daysSet.add(h.diaSemana);
            if (h.horaInicio.length >= 5) {
              startStr ??= h.horaInicio.substring(0, 5);
            }
            if (h.horaFin.length >= 5) {
              endStr ??= h.horaFin.substring(0, 5);
            }
            prof ??= h.profesorName;
            area ??= h.areaName ?? h.lugar;
          }
          if (weekdayFilter != null && !daysSet.contains(weekdayFilter)) {
            continue;
          }
          final sortedDays = daysSet.toList()..sort();
          final daysLabel = _formatDaysCompact(sortedDays);
          final timeRange = (startStr != null && endStr != null)
              ? '$startStr a $endStr'
              : (startStr ?? 'Horario variable');
          final title = weekdayFilter != null
              ? timeRange
              : (daysLabel.isNotEmpty
                  ? '$daysLabel · $timeRange'
                  : ClFormatters.activityName(eq.nombre));

          final subtitleParts = <String>[];
          final profClean = prof?.trim().isNotEmpty == true
              ? ClFormatters.professorName(prof)
              : null;
          final effectiveProf =
              (profClean != null && profClean != 'Por asignar')
                  ? profClean
                  : null;
          if (effectiveProf != null) {
            subtitleParts.add(effectiveProf);
          }
          if (area?.trim().isNotEmpty == true) {
            subtitleParts.add(area!.trim());
          }
          final int? spots = grupo.tieneCupo ? grupo.cupoDisponible : null;
          final bool full = grupo.tieneCupo && (spots ?? 0) <= 0;
          final bool pastToday = isTodaySelected &&
              startStr != null &&
              nowHm.compareTo(startStr) >= 0;

          list.add(
            _SessionOption(
              key: '${grupo.id}-${eq.id}-null',
              grupo: grupo,
              equipo: eq,
              horario: eq.horarios.isNotEmpty ? eq.horarios.first : null,
              title: title,
              startHm: startStr ?? '99:99',
              subtitle: subtitleParts.join(' · '),
              professorName: effectiveProf,
              spotsAvailable: spots,
              tieneCupo: grupo.tieneCupo,
              isFull: full,
              isPast: pastToday,
              weekdays: sortedDays,
            ),
          );
        }
      }
      list.sort((a, b) {
        if (a.isPast != b.isPast) {
          // Primero los horarios próximos disponibles y hasta abajo los que ya pasaron hoy
          return a.isPast ? 1 : -1;
        }
        return a.startHm.compareTo(b.startHm);
      });
      return list;
    }

    // Actividades individuales / grupales: mostrar TODOS los horarios de TODOS los profesores/clases de ese día
    for (final grupo in grupos) {
      for (final eq in grupo.equipos) {
        for (final h in eq.horarios) {
          if (weekdayFilter != null &&
              weekdayFilter > 0 &&
              h.diaSemana != weekdayFilter) {
            continue;
          }
          final start = h.horaInicio.length >= 5
              ? h.horaInicio.substring(0, 5)
              : h.horaInicio;
          final end =
              h.horaFin.length >= 5 ? h.horaFin.substring(0, 5) : h.horaFin;
          final dayLabel = _formatDaysCompact([h.diaSemana]);
          final title = weekdayFilter != null
              ? '$start a $end'
              : '$dayLabel · $start a $end';

          final profClean = h.profesorName?.trim().isNotEmpty == true
              ? ClFormatters.professorName(h.profesorName)
              : null;
          final effectiveProf =
              (profClean != null && profClean != 'Por asignar')
                  ? profClean
                  : null;
          final placeClean = h.areaName?.trim().isNotEmpty == true
              ? h.areaName!.trim()
              : (h.lugar?.trim().isNotEmpty == true ? h.lugar!.trim() : null);

          // Solo profesor y área donde se impartirá (sin el título de la clase/grupo)
          final subtitleParts = <String>[
            if (effectiveProf != null) effectiveProf,
            if (placeClean != null) placeClean,
          ];

          final int? spots = _spotsAvailableForDate(grupo, h, selectedDate);
          final bool tieneCupo =
              h.tieneCupo || grupo.tieneCupo || spots != null;
          final bool full = tieneCupo && spots != null && spots <= 0;
          // Si es hoy y la hora de inicio ya pasó (ej. 08:00 cuando son las 13:41), queda inhabilitada
          final bool pastToday =
              isTodaySelected && start.length >= 5 && nowHm.compareTo(start) >= 0;

          list.add(
            _SessionOption(
              key: '${grupo.id}-${eq.id}-${h.id}',
              grupo: grupo,
              equipo: eq,
              horario: h,
              title: title,
              startHm: start,
              subtitle: subtitleParts.join(' · '),
              professorName: effectiveProf,
              spotsAvailable: spots,
              tieneCupo: tieneCupo,
              isFull: full,
              isPast: pastToday,
              weekdays: [h.diaSemana],
            ),
          );
        }
      }
    }

    list.sort((a, b) {
      // 1. Poner primero los horarios que aún no pasan (del más cercano al actual hacia el más lejano)
      //    y mandar hasta el final de la lista los horarios de hoy que ya pasaron.
      if (a.isPast != b.isPast) {
        return a.isPast ? 1 : -1;
      }
      final da = a.weekdays.isNotEmpty ? a.weekdays.first : 9;
      final db = b.weekdays.isNotEmpty ? b.weekdays.first : 9;
      if (da != db) return da.compareTo(db);
      final cmpTime = a.startHm.compareTo(b.startHm);
      if (cmpTime != 0) return cmpTime;
      return a.subtitle.compareTo(b.subtitle);
    });
    return list;
  }

  static String _formatDaysCompact(List<int> weekdays) {
    if (weekdays.isEmpty) return '';
    const names = ['', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final valid = weekdays.where((d) => d >= 1 && d <= 7).toSet().toList()
      ..sort();
    if (valid.isEmpty) return '';
    if (valid.length == 1) return names[valid.first];
    if (valid.length == 2) {
      return '${names[valid[0]]} y ${names[valid[1]].toLowerCase()}';
    }
    return valid.map((d) => names[d]).join(', ');
  }

  static String _audienceLabel(ActivityGroupModel? g) {
    if (g == null) return 'Todas las edades';
    if (g.edadMin != null && g.edadMax != null) {
      return 'De ${g.edadMin} a ${g.edadMax} años';
    }
    if (g.edadMin != null) {
      return 'Mayores de ${g.edadMin} años';
    }
    if (g.edadMax != null) {
      return 'Menores de ${g.edadMax} años';
    }
    return 'Todas las edades';
  }

  static String _audienceEyebrow(ActivityGroupModel? g) {
    if (g == null) return 'SOCIOS';
    if (g.edadMax != null && g.edadMax! <= 17) return 'INFANTIL';
    if (g.edadMin != null && g.edadMin! >= 60) return '60 Y MÁS';
    return 'ADULTOS';
  }

  static String _categoryEyebrow(ActivityModel activity) {
    final lower = activity.nombre.toLowerCase();
    if (lower.contains('danza') ||
        lower.contains('baile') ||
        lower.contains('árabe') ||
        lower.contains('arabe')) {
      return 'DANZA';
    }
    if (lower.contains('pilates')) return 'PILATES';
    if (lower.contains('yoga') || lower.contains('tai chi')) return 'BIENESTAR';
    if (lower.contains('aqua') || lower.contains('natación') || lower.contains('natacion')) {
      return 'ACUÁTICAS';
    }
    if (lower.contains('acondicionamiento') ||
        lower.contains('pesas') ||
        lower.contains('trx')) {
      return 'FUERZA';
    }
    if (activity.tipo != null && activity.tipo!.isNotEmpty) {
      return activity.tipo!.replaceAll('_', ' ').toUpperCase();
    }
    return 'ACTIVIDAD';
  }

  String _seatNoun(ActivityModel a) {
    final lower = a.nombre.toLowerCase();
    if (lower.contains('pilates')) return 'cama';
    if (lower.contains('spinning') || lower.contains('bikla')) return 'bici';
    if (lower.contains('tenis') || lower.contains('pádel') || lower.contains('padel')) {
      return 'cancha';
    }
    return 'lugar';
  }

  String _seatNounPlural(ActivityModel a) {
    final w = _seatNoun(a);
    return w == 'lugar' ? 'lugares' : '${w}s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final favoriteIds = ref.watch(favoriteActivityIdsProvider);
    final isFav = favoriteIds.contains(widget.activity.id);

    final grupos = widget.activity.grupos;
    final upcomingDays = _computeUpcomingDays(grupos);
    final useDayTabs = upcomingDays.isNotEmpty;

    DateTime? activeDay = _selectedDate;
    if (useDayTabs &&
        (activeDay == null ||
            !upcomingDays.any((d) => _isSameCalendarDay(d, activeDay!)))) {
      activeDay = upcomingDays.first;
    }

    final now = DateTime.now();
    final allDayOptions = _buildSessionOptions(
      grupos,
      selectedDate: useDayTabs ? activeDay : null,
      now: now,
    );

    // Contabilizar los profesores disponibles en este día para habilitar filtro solo si hay > 1
    final Map<String, int> professorCountsForDay = {};
    for (final opt in allDayOptions) {
      final p = opt.professorName;
      if (p != null && p.isNotEmpty) {
        professorCountsForDay[p] = (professorCountsForDay[p] ?? 0) + 1;
      }
    }
    final bool hasMultipleProfessorsOnDay = professorCountsForDay.length > 1;
    final String? effectiveProfessorFilter =
        (hasMultipleProfessorsOnDay &&
                _selectedProfessorFilter != null &&
                professorCountsForDay.containsKey(_selectedProfessorFilter))
            ? _selectedProfessorFilter
            : null;

    final sessionOptions = effectiveProfessorFilter != null
        ? allDayOptions
            .where((o) => o.professorName == effectiveProfessorFilter)
            .toList()
        : allDayOptions;

    final selectedOption = sessionOptions
            .where((o) => o.key == _selectedScheduleKey && o.isSelectable)
            .firstOrNull ??
        sessionOptions.where((o) => o.isSelectable).firstOrNull;
    final activeGroup = selectedOption?.grupo ?? grupos.firstOrNull;

    final resolvedBanner =
        ApiEndpoints.resolveMediaUrl(widget.activity.bannerUrl);
    final cleanTitle = ClFormatters.activityName(widget.activity.nombre);
    final eyebrow = _groupHasAgeRestriction(activeGroup)
        ? '${_categoryEyebrow(widget.activity)} · ${_audienceEyebrow(activeGroup)}'
        : _categoryEyebrow(widget.activity);

    // Ubicación principal (Dónde)
    final rawClub = (widget.activity.clubName ?? 'Centro Libanés')
        .replaceAll('Centro Libanés - ', '')
        .trim();
    String? firstArea;
    for (final g in grupos) {
      for (final eq in g.equipos) {
        for (final h in eq.horarios) {
          if (h.areaName?.trim().isNotEmpty == true) {
            firstArea = h.areaName!.trim();
            break;
          } else if (h.lugar?.trim().isNotEmpty == true) {
            firstArea = h.lugar!.trim();
            break;
          }
        }
        if (firstArea != null) break;
      }
      if (firstArea != null) break;
    }

    final whereTitle = firstArea != null
        ? ClFormatters.location(firstArea, unit: rawClub)
        : ClFormatters.location(rawClub);
    final whereSubtitle = _cleanActivityDescription(widget.activity.descripcion);
    final hasAgeRestriction = _groupHasAgeRestriction(activeGroup);

    final requiresSeat = selectedOption != null
        ? selectedOption.grupo.requiereSeleccionLugares
        : grupos.any((g) => g.requiereSeleccionLugares);
    final seatWord = _seatNoun(widget.activity);
    final profileForCta = ref.watch(profileProvider).valueOrNull;
    final hasFamilyMembers =
        (profileForCta?.associatedMembers.isNotEmpty ?? false);
    final primaryCtaLabel = requiresSeat
        ? (hasFamilyMembers
            ? 'Continuar · elegir ${_seatNounPlural(widget.activity)}'
            : 'Elegir mi $seatWord')
        : 'Inscribirme';

    DateTime? selectedSessionDate = useDayTabs ? activeDay : null;
    if (selectedSessionDate == null &&
        selectedOption != null &&
        selectedOption.weekdays.isNotEmpty) {
      final targetWd = selectedOption.weekdays.first;
      final startHm = selectedOption.startHm;
      final nowHm = _nowHm(now);
      for (int i = 0; i < 8; i++) {
        final cand =
            DateTime(now.year, now.month, now.day).add(Duration(days: i));
        if (cand.weekday == targetWd) {
          if (i == 0 && nowHm.compareTo(startHm) >= 0) continue;
          selectedSessionDate = cand;
          break;
        }
      }
    }

    final mediaQuery = MediaQuery.of(context);
    final topSafePadding = mediaQuery.padding.top;
    // Altura fija del encabezado pegajoso (StatusBar al anclarse + Eyebrow/Título + ClDayPicker + Tira de profesores si aplica)
    double stickyScheduleHeaderHeight = topSafePadding + 62.0;
    if (useDayTabs && activeDay != null) {
      stickyScheduleHeaderHeight += 76.0; // 12 gap + 64 ClDayPicker
    }
    if (hasMultipleProfessorsOnDay) {
      stickyScheduleHeaderHeight += 46.0; // 10 gap + 36 ClProfessorFilterBar
    }

    // Calcular el máximo de horarios entre los días disponibles y el alto mínimo del área
    // visible debajo del encabezado fijo para que al hacer slide entre un día con 5 horarios
    // y uno con 2 horarios la pantalla jamás se encoja ni dé saltos verticales.
    int maxSchedulesAcrossDays = sessionOptions.length;
    if (useDayTabs) {
      for (final d in upcomingDays) {
        final cnt = _buildSessionOptions(
          grupos,
          selectedDate: d,
          now: now,
        ).length;
        if (cnt > maxSchedulesAcrossDays) {
          maxSchedulesAcrossDays = cnt;
        }
      }
    }
    final bottomBarApprox =
        ClTokens.buttonHeight + mediaQuery.padding.bottom + ClTokens.space8;
    final minStableScheduleViewportHeight = (mediaQuery.size.height -
            stickyScheduleHeaderHeight -
            bottomBarApprox)
        .clamp(220.0, 900.0);

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // 1. Portada con foto 420 px + botones flotantes + Tarjeta de metadatos
                    SliverToBoxAdapter(
                      child: ResponsiveContainer(
                        padding: 0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Stack(
                              children: [
                                ClHeroCover(
                                  height: ClTokens.heroDetailHeight,
                                  image: clCachedImageProvider(
                                    resolvedBanner,
                                    cacheWidth: 900,
                                  ),
                                  eyebrow: eyebrow,
                                  title: cleanTitle,
                                ),
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  child: ClDetailTopBar(
                                    title: '',
                                    overPhoto: true,
                                    actions: [
                                      ClIconButton(
                                        icon: isFav
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        iconColor: isFav
                                            ? const Color(0xFFD9385A)
                                            : null,
                                        semanticLabel: isFav
                                            ? 'Quitar de favoritos'
                                            : 'Guardar en favoritos',
                                        onPressed: () => ref
                                            .read(favoriteActivityIdsProvider
                                                .notifier)
                                            .toggle(widget.activity.id),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            // Tarjeta de metadatos (sube 24 px sobre el fundido)
                            Transform.translate(
                              offset:
                                  const Offset(0, -ClTokens.heroOverlapNext),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: ClTokens.marginCompact,
                                ),
                                child: ClCard(
                                  padding: EdgeInsets.zero,
                                  child: Column(
                                    children: [
                                      ClListItem(
                                        icon: Icons.location_on_outlined,
                                        title: whereTitle,
                                        subtitle: whereSubtitle,
                                      ),
                                      if (hasAgeRestriction) ...[
                                        Divider(
                                            color: cs.outlineVariant,
                                            height: 1),
                                        ClListItem(
                                          icon: Icons.groups_outlined,
                                          title: _audienceLabel(activeGroup),
                                        ),
                                      ],
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.payments_outlined,
                                        title: widget.activity.tieneCosto
                                            ? (widget.activity.planes.length > 1
                                                ? 'Desde \$${(widget.activity.monto ?? widget.activity.planes.first.monto).toStringAsFixed(0)} · ${widget.activity.planes.length} planes'
                                                : (widget.activity.monto != null
                                                    ? '\$${widget.activity.monto!.toStringAsFixed(0)} por inscripción'
                                                    : 'Actividad con costo'))
                                            : 'Sin costo',
                                        subtitle: widget.activity.tieneCosto
                                            ? (requiresSeat
                                                ? (widget.activity.planes
                                                            .length >
                                                        1
                                                    ? '${widget.activity.planes.map((p) => p.nombre).join(" · ")} · eliges tu $seatWord por sesión'
                                                    : 'Eliges tu $seatWord en el mapa para la sesión')
                                                : (widget.activity.planes
                                                            .length >
                                                        1
                                                    ? widget.activity.planes
                                                        .map((p) => p.nombre)
                                                        .join(' · ')
                                                    : 'Pago en la app, kiosco o recepción'))
                                            : 'Incluida en tu membresía',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // 2. Encabezado FIJO (Sticky) al hacer scroll por muchos horarios:
                    //    Incluye "Elige un horario", el selector de días y la tira visible de profesores.
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: ClStickyHeaderDelegate(
                        extentHeight: stickyScheduleHeaderHeight,
                        builder: (stickyCtx, isPinned) {
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            decoration: BoxDecoration(
                              color: isPinned
                                  ? cs.surface
                                  : Colors.transparent,
                              border: Border(
                                bottom: BorderSide(
                                  color: isPinned
                                      ? cs.outlineVariant.withValues(alpha: 0.6)
                                      : Colors.transparent,
                                ),
                              ),
                              boxShadow: isPinned
                                  ? [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.06),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : const [],
                            ),
                            child: ResponsiveContainer(
                              padding: 0,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  ClTokens.marginCompact,
                                  isPinned ? topSafePadding + 6.0 : 4.0,
                                  ClTokens.marginCompact,
                                  8.0,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        if (isPinned) ...[
                                          SizedBox(
                                            width: 34,
                                            height: 34,
                                            child: IconButton(
                                              padding: EdgeInsets.zero,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: 'Regresar',
                                              icon: Icon(
                                                Icons.arrow_back_rounded,
                                                size: 20,
                                                color: cs.onSurface,
                                              ),
                                              onPressed: () =>
                                                  Navigator.of(context)
                                                      .maybePop(),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                useDayTabs &&
                                                        selectedSessionDate !=
                                                            null
                                                    ? ClFormatters.friendlyDate(
                                                            selectedSessionDate)
                                                        .toUpperCase()
                                                    : 'HORARIOS',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: context.clType.eyebrow
                                                    .copyWith(
                                                  color: cl.accent,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                isPinned
                                                    ? '$cleanTitle · Horarios'
                                                    : 'Elige un horario',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: (isPinned
                                                        ? tt.titleMedium
                                                        : tt.headlineSmall)
                                                    ?.copyWith(
                                                  color: cs.onSurface,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (useDayTabs && activeDay != null) ...[
                                      const SizedBox(height: 10),
                                      ClDayPicker(
                                        days: upcomingDays,
                                        selectedDay: activeDay,
                                        pageProgress: _dayPageProgress,
                                        daysWithClasses: upcomingDays
                                            .map(
                                              (dt) =>
                                                  '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}',
                                            )
                                            .toSet(),
                                        onDaySelected: (picked) =>
                                            _selectCalendarDay(picked, grupos),
                                      ),
                                    ],
                                    if (hasMultipleProfessorsOnDay) ...[
                                      const SizedBox(height: 10),
                                      ClProfessorFilterBar(
                                        professorCounts: professorCountsForDay,
                                        selectedProfessor:
                                            effectiveProfessorFilter,
                                        totalSchedulesCount:
                                            allDayOptions.length,
                                        onSelected: (pickedProf) {
                                          setState(() {
                                            _selectedProfessorFilter =
                                                pickedProf;
                                            final nextVisible =
                                                pickedProf == null
                                                    ? allDayOptions
                                                    : allDayOptions
                                                        .where((o) =>
                                                            o.professorName ==
                                                            pickedProf)
                                                        .toList();
                                            _selectedScheduleKey = nextVisible
                                                .where((o) => o.isSelectable)
                                                .firstOrNull
                                                ?.key;
                                          });
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    // 3. Lista / Carrusel tipo Instagram de horarios del día
                    SliverToBoxAdapter(
                      child: ResponsiveContainer(
                        padding: 0,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            ClTokens.marginCompact,
                            ClTokens.space3,
                            ClTokens.marginCompact,
                            ClTokens.space6,
                          ),
                          child: (useDayTabs && activeDay != null)
                              ? ClExpandableDayPageView(
                                  days: upcomingDays,
                                  selectedDay: activeDay,
                                  pageProgressNotifier: _dayPageProgress,
                                  minViewportHeight:
                                      minStableScheduleViewportHeight,
                                  initialEstimatedHeight:
                                      (maxSchedulesAcrossDays.clamp(1, 20) *
                                              92.0) +
                                          8.0,
                                  onDayChanged: (picked) =>
                                      _selectCalendarDay(picked, grupos),
                                  dayBuilder: (pageCtx, pageDay, _) {
                                    final isCurrentActiveDay =
                                        _isSameCalendarDay(
                                            pageDay, activeDay!);
                                    final pageAllOpts = isCurrentActiveDay
                                        ? allDayOptions
                                        : _buildSessionOptions(
                                            grupos,
                                            selectedDate: pageDay,
                                            now: now,
                                          );
                                    final pageProfCounts = <String, int>{};
                                    for (final o in pageAllOpts) {
                                      final p = o.professorName;
                                      if (p != null && p.isNotEmpty) {
                                        pageProfCounts[p] =
                                            (pageProfCounts[p] ?? 0) + 1;
                                      }
                                    }
                                    final pageEffProf = (pageProfCounts
                                                    .length >
                                                1 &&
                                            _selectedProfessorFilter != null &&
                                            pageProfCounts.containsKey(
                                                _selectedProfessorFilter))
                                        ? _selectedProfessorFilter
                                        : null;
                                    final pageOpts = pageEffProf != null
                                        ? pageAllOpts
                                            .where((o) =>
                                                o.professorName == pageEffProf)
                                            .toList()
                                        : pageAllOpts;

                                    if (pageOpts.isEmpty) {
                                      return ClCard(
                                        child: Text(
                                          'Por el momento no hay horarios disponibles en este día.',
                                          style: tt.bodyMedium?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      );
                                    }

                                    final pageSelectedOpt = isCurrentActiveDay
                                        ? selectedOption
                                        : pageOpts
                                            .where((o) => o.isSelectable)
                                            .firstOrNull;

                                    return Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: pageOpts
                                          .map(
                                            (opt) => _buildSessionOptionCard(
                                              pageCtx,
                                              opt: opt,
                                              isSelected:
                                                  pageSelectedOpt?.key ==
                                                          opt.key &&
                                                      opt.isSelectable,
                                              seatWord: seatWord,
                                              onTap: () => setState(() {
                                                _selectedDate = pageDay;
                                                _selectedScheduleKey = opt.key;
                                              }),
                                            ),
                                          )
                                          .toList(),
                                    );
                                  },
                                )
                              : (sessionOptions.isEmpty
                                  ? ClCard(
                                      child: Text(
                                        'Por el momento no hay horarios disponibles para esta actividad.',
                                        style: tt.bodyMedium?.copyWith(
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: sessionOptions
                                          .map(
                                            (opt) => _buildSessionOptionCard(
                                              context,
                                              opt: opt,
                                              isSelected:
                                                  selectedOption?.key ==
                                                          opt.key &&
                                                      opt.isSelectable,
                                              seatWord: seatWord,
                                              onTap: () => setState(() =>
                                                  _selectedScheduleKey =
                                                      opt.key),
                                            ),
                                          )
                                          .toList(),
                                    )),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Barra inferior fija con la única acción principal (Sección 3.1: 1 botón relleno por pantalla)
              Container(
                padding: EdgeInsets.fromLTRB(
                  ClTokens.marginCompact,
                  ClTokens.space3,
                  ClTokens.marginCompact,
                  MediaQuery.of(context).padding.bottom + ClTokens.space4,
                ),
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.92),
                  border: Border(
                    top: BorderSide(
                      color: cs.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                child: ResponsiveContainer(
                  padding: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: ClTokens.buttonHeight,
                        child: FilledButton(
                          onPressed: selectedOption != null &&
                                  selectedOption.isSelectable
                              ? () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => _ActivityEnrollmentWizard(
                                        activity: widget.activity,
                                        group: selectedOption.grupo,
                                        session: selectedOption,
                                        sessionDate: selectedSessionDate,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          child: Text(primaryCtaLabel),
                        ),
                      ),
                      if (selectedOption == null ||
                          !selectedOption.isSelectable) ...[
                        const SizedBox(height: ClTokens.space2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 15,
                              color: cs.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              sessionOptions.isNotEmpty &&
                                      sessionOptions.every((o) => o.isPast)
                                  ? 'Los horarios de hoy ya terminaron · elige otro día'
                                  : 'Elige un horario disponible',
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SessionOption {
  final String key;
  final ActivityGroupModel grupo;
  final ActivityTeamModel equipo;
  final ActivityScheduleModel? horario;
  final String title;
  final String startHm;
  final String subtitle;
  final String? professorName;
  final int? spotsAvailable;
  final bool tieneCupo;
  final bool isFull;
  final bool isPast;
  final List<int> weekdays;

  bool get isSelectable => !isFull && !isPast;

  const _SessionOption({
    required this.key,
    required this.grupo,
    required this.equipo,
    required this.horario,
    required this.title,
    required this.startHm,
    required this.subtitle,
    this.professorName,
    required this.spotsAvailable,
    required this.tieneCupo,
    required this.isFull,
    this.isPast = false,
    required this.weekdays,
  });
}

// =============================================================================
// ASISTENTE DE INSCRIPCIÓN Y PAGO POR PASOS (Pantallas 3.4, 3.5, 3.8, 3.9, 3.10, 3.13 y 7.3)
// =============================================================================

enum _WizardStage {
  seat, // 3.8 Elige tu lugar / cama
  beneficiary, // 3.4 ¿Para quién es?
  packageChoice, // 3.9 ¿Cómo la pagas? (actividades con costo)
  reviewConfirm, // 3.5 Revisa y confirma (sin costo) o 3.10 Revisa y paga (con costo)
}

class _BeneficiaryEntry {
  final int id;
  final int entityId;
  final String rawName;
  final String cleanName;
  final String roleLabel;
  final int? age;
  final bool isTitular;
  final List<int> clubAccess;

  const _BeneficiaryEntry({
    required this.id,
    required this.entityId,
    required this.rawName,
    required this.cleanName,
    required this.roleLabel,
    required this.age,
    required this.isTitular,
    required this.clubAccess,
  });
}

class _ActivityEnrollmentWizard extends ConsumerStatefulWidget {
  final ActivityModel activity;
  final ActivityGroupModel group;
  final _SessionOption session;
  final DateTime? sessionDate;

  const _ActivityEnrollmentWizard({
    required this.activity,
    required this.group,
    required this.session,
    this.sessionDate,
  });

  @override
  ConsumerState<_ActivityEnrollmentWizard> createState() =>
      _ActivityEnrollmentWizardState();
}

class _ActivityEnrollmentWizardState
    extends ConsumerState<_ActivityEnrollmentWizard> {
  late final List<_WizardStage> _stages;
  int _stageIndex = 0;

  final List<String> _selectedLugares = [];
  final Set<int> _selectedBeneficiaryIds = {};
  bool _beneficiariesInitialized = false;
  int _selectedPackageIdx = 0; // 0 = 1 clase, 1 = 5 clases, 2 = 10 clases
  String _paymentMethod = 'card_new'; // 'card_saved' | 'card_new' | 'kiosk' | 'titular_request'

  TermsStatus? _termsStatus;
  bool _termsAccepted = true;
  bool _isSubmitting = false;
  String? _enrollmentError;
  Map<String, dynamic>? _pendingEnrollmentData;

  final _cardNumberCtrl = TextEditingController();
  final _cardHolderCtrl = TextEditingController();
  final _expMonthCtrl = TextEditingController();
  final _expYearCtrl = TextEditingController();
  final _cvvCtrl = TextEditingController();
  TextEditingController? _savedCardCvvCtrlRef;
  TextEditingController get _savedCardCvvCtrl =>
      _savedCardCvvCtrlRef ??= TextEditingController();
  TextEditingController? _walletPhoneCtrlRef;
  TextEditingController get _walletPhoneCtrl {
    if (_walletPhoneCtrlRef == null) {
      final initial = ref.read(karloPayWalletProvider).phoneNumber;
      _walletPhoneCtrlRef = TextEditingController(text: initial);
    }
    return _walletPhoneCtrlRef!;
  }

  TextEditingController? _walletOtpCtrlRef;
  TextEditingController get _walletOtpCtrl =>
      _walletOtpCtrlRef ??= TextEditingController();
  bool _walletPhoneSyncedFromProfile = false;

  String _cardType = 'credit'; // 'credit' | 'debit'
  String? _selectedSavedCardId;
  bool? _saveNewCardForFutureRef;
  bool get _saveNewCardForFuture => _saveNewCardForFutureRef ?? false;
  set _saveNewCardForFuture(bool v) => _saveNewCardForFutureRef = v;

  @override
  void dispose() {
    _cardNumberCtrl.dispose();
    _cardHolderCtrl.dispose();
    _expMonthCtrl.dispose();
    _expYearCtrl.dispose();
    _cvvCtrl.dispose();
    _savedCardCvvCtrlRef?.dispose();
    _walletPhoneCtrlRef?.dispose();
    _walletOtpCtrlRef?.dispose();
    super.dispose();
  }

  KarloPaySavedCard? _resolveActiveSavedCard(List<KarloPaySavedCard> cards) {
    if (cards.isEmpty) return null;
    if (_selectedSavedCardId != null) {
      for (final c in cards) {
        if (c.id == _selectedSavedCardId) return c;
      }
    }
    for (final c in cards) {
      if (c.isDefault) return c;
    }
    return cards.first;
  }

  ActivityAreaPlanoModel? _resolveEffectiveWizardPlano() {
    final h = widget.session.horario;
    if (h?.plano != null && h!.plano!.posiciones.isNotEmpty) {
      return h.plano;
    }
    for (final eq in widget.group.equipos) {
      for (final sib in eq.horarios) {
        if (sib.plano != null && sib.plano!.posiciones.isNotEmpty) {
          return sib.plano;
        }
      }
    }
    ActivityAreaPlanoModel? singleActPlano;
    int? singleActAreaId;
    bool multipleDistinctPlans = false;
    for (final g in widget.activity.grupos) {
      for (final eq in g.equipos) {
        for (final sib in eq.horarios) {
          if (sib.plano != null && sib.plano!.posiciones.isNotEmpty) {
            if (singleActPlano == null) {
              singleActPlano = sib.plano;
              singleActAreaId = sib.areaId;
            } else if (sib.areaId != null &&
                singleActAreaId != null &&
                sib.areaId != singleActAreaId) {
              multipleDistinctPlans = true;
            }
          }
        }
      }
    }
    return multipleDistinctPlans ? null : singleActPlano;
  }

  @override
  void initState() {
    super.initState();
    final needsSeat = widget.group.requiereSeleccionLugares ||
        _resolveEffectiveWizardPlano() != null;
    final hasCost = widget.activity.tieneCosto &&
        ((widget.activity.monto ?? 0) > 0 || widget.activity.planes.isNotEmpty);
    final hasMultiplePlans = hasCost && widget.activity.planes.length > 1;

    // Siempre permitir elegir para quién es (1 o más personas de la familia),
    // después elegir en el mapa tantos lugares como personas seleccionadas,
    // y mostrar el selector de planes únicamente si la actividad configuró múltiples planes.
    _stages = [
      _WizardStage.beneficiary,
      if (needsSeat) _WizardStage.seat,
      if (hasMultiplePlans) _WizardStage.packageChoice,
      _WizardStage.reviewConfirm,
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTerms();
      if (!mounted) return;
      final canPay = _canPayDirectly();
      final wallet = ref.read(karloPayWalletProvider);
      final cards = ref.read(karloPayCardsProvider).valueOrNull ?? const [];
      setState(() {
        if (hasCost && !canPay) {
          _paymentMethod = 'titular_request';
        } else if (wallet.isSessionValid && cards.isNotEmpty) {
          _paymentMethod = 'card_saved';
        } else {
          _paymentMethod = 'card_new';
        }
      });
    });
  }

  Future<void> _loadTerms() async {
    final status = await ref.read(termsProvider).checkTerms('actividades');
    if (mounted) {
      setState(() {
        _termsStatus = status;
        _termsAccepted = status.accepted || !status.required;
      });
    }
  }

  String get _seatWord {
    final lower = widget.activity.nombre.toLowerCase();
    if (lower.contains('pilates')) return 'cama';
    if (lower.contains('spinning') || lower.contains('bikla')) return 'bici';
    if (lower.contains('tenis') || lower.contains('pádel') || lower.contains('padel')) {
      return 'cancha';
    }
    return 'lugar';
  }

  String get _seatWordPlural => _seatWord == 'lugar' ? 'lugares' : '${_seatWord}s';

  int get _maxSelectablePeople {
    final spots = widget.session.spotsAvailable;
    if (spots != null && spots > 0) return spots;
    return 12;
  }

  void _syncSelectedLugaresCap(int targetCount) {
    if (_selectedLugares.length > targetCount) {
      _selectedLugares.removeRange(targetCount, _selectedLugares.length);
    }
  }

  void _resetPendingCheckoutDraft() {
    _pendingEnrollmentData = null;
  }

  void _toggleBeneficiarySelection(_BeneficiaryEntry m) {
    if (!_isEligibleMember(m)) return;
    setState(() {
      _resetPendingCheckoutDraft();
      if (_selectedBeneficiaryIds.contains(m.id)) {
        if (_selectedBeneficiaryIds.length > 1) {
          _selectedBeneficiaryIds.remove(m.id);
        }
      } else {
        if (_selectedBeneficiaryIds.length >= _maxSelectablePeople) {
          ToastAlerts.showError(
            context,
            'Solo quedan $_maxSelectablePeople lugares disponibles en este horario.',
          );
          return;
        }
        _selectedBeneficiaryIds.add(m.id);
      }
      _syncSelectedLugaresCap(_selectedBeneficiaryIds.length);
    });
  }

  void _toggleSeatSelection(String label, int requiredCount) {
    setState(() {
      _resetPendingCheckoutDraft();
      if (_selectedLugares.contains(label)) {
        _selectedLugares.remove(label);
      } else {
        if (requiredCount <= 1) {
          _selectedLugares
            ..clear()
            ..add(label);
        } else if (_selectedLugares.length < requiredCount) {
          _selectedLugares.add(label);
        } else {
          // Reemplazar el último lugar elegido para facilitar cambiar de opción sin tener que desmarcar primero
          _selectedLugares[_selectedLugares.length - 1] = label;
        }
      }
    });
  }

  List<_BeneficiaryEntry> _buildFamilyMembers() {
    final profile = ref.watch(profileProvider).valueOrNull;
    final authMember = ref.watch(authProvider);
    final List<_BeneficiaryEntry> list = [];

    if (profile != null) {
      final rawTitular =
          profile.fullname.replaceFirst(RegExp(r'^\d+\s*'), '').trim();
      list.add(
        _BeneficiaryEntry(
          id: int.tryParse(profile.id) ?? 0,
          entityId: int.tryParse(profile.entityid) ?? 0,
          rawName: rawTitular,
          cleanName: ClFormatters.memberName(rawTitular),
          roleLabel: 'Tú · titular',
          age: profile.age,
          isTitular: true,
          clubAccess: profile.clubAccess,
        ),
      );
      for (final m in profile.associatedMembers) {
        if (m.fullname.trim().isEmpty) continue;
        final rawM = m.fullname.replaceFirst(RegExp(r'^\d+\s*'), '').trim();
        final rel = m.memberType.trim().isNotEmpty
            ? ClFormatters.activityName(m.memberType)
            : 'Familiar';
        list.add(
          _BeneficiaryEntry(
            id: int.tryParse(m.id) ?? 0,
            entityId: int.tryParse(m.membershipNumber) ?? 0,
            rawName: rawM,
            cleanName: ClFormatters.memberName(rawM),
            roleLabel: m.age != null ? '$rel · ${m.age} años' : rel,
            age: m.age,
            isTitular: false,
            clubAccess: m.clubAccess,
          ),
        );
      }
    } else if (authMember != null) {
      final raw =
          authMember.fullName.replaceFirst(RegExp(r'^\d+\s*'), '').trim();
      list.add(
        _BeneficiaryEntry(
          id: int.tryParse(authMember.id) ?? 0,
          entityId: int.tryParse(authMember.membershipNumber) ?? 0,
          rawName: raw,
          cleanName: ClFormatters.memberName(raw),
          roleLabel: authMember.isTitular ? 'Tú · titular' : 'Tú · asociado',
          age: authMember.age,
          isTitular: authMember.isTitular,
          clubAccess: const [],
        ),
      );
    }

    if (!_beneficiariesInitialized && list.isNotEmpty) {
      final firstEligible = list.where(_isEligibleMember).firstOrNull;
      if (firstEligible != null) {
        _selectedBeneficiaryIds.add(firstEligible.id);
      } else {
        _selectedBeneficiaryIds.add(list.first.id);
      }
      _beneficiariesInitialized = true;
    }

    return list;
  }

  List<_BeneficiaryEntry> _getSelectedMembers(List<_BeneficiaryEntry> all) {
    return all
        .where((m) => _selectedBeneficiaryIds.contains(m.id) && _isEligibleMember(m))
        .toList();
  }

  bool get _hasMultiPassPlans => widget.activity.planes
      .any((pl) => pl.numClases != null && pl.numClases! >= 1);

  static (String, String)? _parseAgendaRangeHm(String? rangeStr) {
    if (rangeStr == null || rangeStr.isEmpty) return null;
    final m = RegExp(r'(\d{2}:\d{2}).*?(\d{2}:\d{2})').firstMatch(rangeStr);
    if (m == null) return null;
    return (m.group(1)!, m.group(2)!);
  }

  /// Revisa si el integrante `b` ya tiene OTRA actividad/horario empalmado en el MISMO club
  /// en la fecha seleccionada (permite empalme si es en otro club diferente, ej. Hermes vs Glaciar,
  /// y permite recomprar otro paquete de pases encadenado en este mismo horario).
  String? _sameClubScheduleOverlapReason(_BeneficiaryEntry b) {
    final h = widget.session.horario;
    final targetDate = widget.sessionDate;
    if (h == null || targetDate == null) return null;

    final startHm = h.horaInicio.length >= 5
        ? h.horaInicio.substring(0, 5)
        : h.horaInicio;
    final endHm =
        h.horaFin.length >= 5 ? h.horaFin.substring(0, 5) : h.horaFin;
    if (startHm.length < 5 || endHm.length < 5) return null;

    final targetDateStr = _ActivitySubscriptionViewState._ymd(targetDate);
    final agendaItems = ref.watch(familyAgendaProvider).valueOrNull ?? const [];
    final socioIdStr = b.id.toString();

    for (final ag in agendaItems) {
      if (ag.isMatch || ag.tipo != 'clase') continue;
      if (ag.socioId.isNotEmpty && ag.socioId != socioIdStr) continue;
      // Si es otro club diferente (ej. Hermes vs Glaciar), sí se permite
      if (ag.clubId != null && ag.clubId != widget.activity.clubId) continue;

      final agDate = ag.fechaSesion != null && ag.fechaSesion!.length >= 10
          ? ag.fechaSesion!.substring(0, 10)
          : _ActivitySubscriptionViewState._ymd(
              DateTime.fromMillisecondsSinceEpoch(ag.timestamp * 1000),
            );
      if (agDate != targetDateStr) continue;

      // Si es exactamente este mismo horario y la actividad maneja paquetes de pases,
      // el backend encadenará el nuevo paquete a partir de su siguiente semana libre.
      if (ag.horarioId == h.id && _hasMultiPassPlans) {
        continue;
      }

      final parsed = _parseAgendaRangeHm(ag.timeRange);
      if (parsed == null) continue;
      final (exStart, exEnd) = parsed;
      if (startHm.compareTo(exEnd) < 0 && endHm.compareTo(exStart) > 0) {
        final cleanTitle =
            ClFormatters.activityName(ag.title.split('·').first.trim());
        return 'Ya tiene $cleanTitle ($exStart a $exEnd) en este mismo club';
      }
    }
    return null;
  }

  String? _ineligibilityReason(_BeneficiaryEntry b) {
    final minA = widget.group.edadMin;
    final maxA = widget.group.edadMax;
    if (minA != null && (b.age == null || b.age! < minA)) {
      return 'Esta actividad es para mayores de $minA años';
    }
    if (maxA != null && (b.age == null || b.age! > maxA)) {
      return 'Esta actividad es para menores de $maxA años';
    }
    if (b.clubAccess.isNotEmpty &&
        !b.clubAccess.contains(widget.activity.clubId)) {
      return 'Sin acceso a esta unidad en su membresía';
    }
    final overlapReason = _sameClubScheduleOverlapReason(b);
    if (overlapReason != null) {
      return overlapReason;
    }
    if (b.entityId != 0 && !_hasMultiPassPlans) {
      final h = widget.session.horario;
      if (h != null && h.alumnosInscritos.contains(b.entityId)) {
        return 'Ya tiene un lugar inscrito en este horario';
      }
    }
    return null;
  }

  bool _isEligibleMember(_BeneficiaryEntry b) =>
      _ineligibilityReason(b) == null;

  double get _unitPrice => widget.activity.monto ?? 0;

  List<Map<String, dynamic>> get _packages {
    if (widget.activity.planes.isNotEmpty) {
      return widget.activity.planes.map((pl) {
        final int? nClases = pl.numClases;
        final int? vigDias = pl.vigenciaDias;
        final autoMeta = <String>[
          if (nClases != null && nClases > 0)
            nClases == 1
                ? '1 sesión reservada'
                : '$nClases sesiones semanales en este horario',
          if (vigDias != null && vigDias > 0)
            'vigencia $vigDias días (puedes cambiar día, hora o $_seatWord)',
        ];
        final customDesc = pl.descripcion?.trim();
        final subtitleText = <String>[
          if (customDesc != null && customDesc.isNotEmpty) customDesc,
          if (customDesc == null || customDesc.isEmpty) ...autoMeta,
          if (customDesc != null &&
              customDesc.isNotEmpty &&
              vigDias != null &&
              vigDias > 0 &&
              !customDesc.toLowerCase().contains('vigencia') &&
              !customDesc.toLowerCase().contains('días'))
            'Vigencia $vigDias días · horario cambiable',
        ].join(' · ');
        return <String, dynamic>{
          'id': pl.id,
          'num_clases': nClases,
          'vigencia_dias': vigDias,
          'title': pl.nombre,
          'subtitle': subtitleText.isNotEmpty
              ? subtitleText
              : 'Plan configurado de la actividad',
          'total': pl.monto,
          'summary': pl.nombre.toLowerCase(),
        };
      }).toList();
    }

    final base = _unitPrice;
    return [
      {
        'title': 'Inscripción',
        'subtitle': 'Sesión seleccionada',
        'total': base,
        'summary': 'inscripción',
      },
    ];
  }

  bool _canPayDirectly() {
    final profile = ref.read(profileProvider).valueOrNull;
    if (profile != null) {
      if (profile.isTitular) return true;
      if (profile.permissions.isNotEmpty) {
        return profile.permissions.contains('finance.pay') ||
            profile.permissions.contains('activities.pay');
      }
    }
    final member = ref.read(authProvider);
    if (member == null) return false;
    if (member.isTitular) return true;
    return member.hasPermission('finance.pay') ||
        member.hasPermission('activities.pay');
  }

  void _openBeneficiaryPickerSheet(List<_BeneficiaryEntry> members) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;
            final tt = Theme.of(ctx).textTheme;
            return ClSwipeDownDismissible(
              child: Container(
              padding: const EdgeInsets.fromLTRB(
                ClTokens.space7,
                ClTokens.space4,
                ClTokens.space7,
                ClTokens.space8,
              ),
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
                    Center(
                      child: Container(
                        width: 32,
                        height: 4,
                        decoration: BoxDecoration(
                          color: cs.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: ClTokens.space5),
                    Text(
                      '¿Para quién es?',
                      style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Puedes seleccionar a una o más personas de tu familia.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: ClTokens.space4),
                    ...members.map((m) {
                      final reason = _ineligibilityReason(m);
                      final eligible = reason == null;
                      final selected =
                          _selectedBeneficiaryIds.contains(m.id) && eligible;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        enabled: eligible,
                        leading: Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: selected ? cs.primary : cs.onSurfaceVariant,
                        ),
                        title: Text(
                          m.cleanName,
                          style: tt.titleSmall?.copyWith(
                            color: eligible
                                ? cs.onSurface
                                : cs.onSurface.withValues(alpha: 0.38),
                          ),
                        ),
                        subtitle: Text(
                          reason ?? m.roleLabel,
                          style: tt.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        onTap: eligible
                            ? () {
                                _toggleBeneficiarySelection(m);
                                setSheetState(() {});
                              }
                            : null,
                      );
                    }),
                    const SizedBox(height: ClTokens.space4),
                    SizedBox(
                      height: ClTokens.buttonHeight,
                      child: FilledButton(
                        onPressed: _selectedBeneficiaryIds.isNotEmpty
                            ? () {
                                Navigator.of(ctx).pop();
                                if (widget.group.requiereSeleccionLugares &&
                                    _selectedLugares.length !=
                                        _selectedBeneficiaryIds.length) {
                                  final seatIdx =
                                      _stages.indexOf(_WizardStage.seat);
                                  if (seatIdx >= 0) {
                                    setState(() => _stageIndex = seatIdx);
                                  }
                                }
                              }
                            : null,
                        child: const Text('Listo'),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            );
          },
        );
      },
    );
  }

  /// Pantalla 3.13: Hoja inferior "Tu cuenta no tiene permiso para pagar"
  void _showNoPaymentPermissionSheet(
    List<_BeneficiaryEntry> beneficiaries,
    String titularFullName,
  ) {
    final titularFirst = titularFullName.isNotEmpty
        ? titularFullName.split(' ').first
        : 'el titular';
    final seatLabel =
        beneficiaries.length > 1 ? _seatWordPlural : _seatWord;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final cl = ctx.clColors;
        final tt = Theme.of(ctx).textTheme;

        return Container(
          padding: const EdgeInsets.fromLTRB(
            ClTokens.space7,
            ClTokens.space4,
            ClTokens.space7,
            ClTokens.space8,
          ),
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
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: ClTokens.space5),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: cl.accentContainer,
                      borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                    ),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: cl.accent,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(height: ClTokens.space4),
                Text(
                  'Tu cuenta no tiene permiso para pagar',
                  style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                ),
                const SizedBox(height: ClTokens.space3),
                Text(
                  '$titularFullName, titular de tu membresía, decide quién paga desde la app. Pídeselo o aparta ${beneficiaries.length > 1 ? "sus $seatLabel" : "tu $seatLabel"} y págalo en caja o kiosco.',
                  style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: ClTokens.space6),
                SizedBox(
                  height: ClTokens.buttonHeight,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      setState(() => _paymentMethod = 'titular_request');
                      _submitEnrollment(beneficiaries, titularName: titularFullName);
                    },
                    child: Text('Pedirle a $titularFirst que pague'),
                  ),
                ),
                const SizedBox(height: ClTokens.space3),
                SizedBox(
                  height: ClTokens.buttonHeight,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      setState(() => _paymentMethod = 'kiosk');
                      _submitEnrollment(beneficiaries, titularName: titularFullName);
                    },
                    child: const Text('Apartar y pagar en caja o kiosco'),
                  ),
                ),
                const SizedBox(height: ClTokens.space2),
                SizedBox(
                  height: ClTokens.minTouchTarget,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Ahora no',
                      style: tt.labelLarge?.copyWith(color: cl.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submitEnrollment(
    List<_BeneficiaryEntry> beneficiaries, {
    String? titularName,
  }) async {
    if (beneficiaries.isEmpty) return;
    if (_termsStatus != null && _termsStatus!.required && !_termsAccepted) {
      if (_termsStatus!.terminos != null) {
        final accepted = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => TermsConditionsView(
              title: 'Términos de Actividades',
              version: _termsStatus!.terminos!.version.toString(),
              content: _termsStatus!.terminos!.contenido,
              onAccept: () async {
                final ok = await ref.read(termsProvider).acceptTerms(
                      'actividades',
                      _termsStatus!.terminos!.version,
                      _termsStatus!.terminos!.id,
                    );
                if (ok && mounted) {
                  setState(() => _termsAccepted = true);
                  Navigator.pop(context, true);
                }
              },
            ),
          ),
        );
        if (accepted != true) return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _enrollmentError = null;
    });

    try {
      final hasCost = widget.activity.tieneCosto &&
          ((widget.activity.monto ?? 0) > 0 ||
              widget.activity.planes.isNotEmpty);
      final isOfflineOrRequestHold =
          _paymentMethod == 'kiosk' || _paymentMethod == 'titular_request';
      final wantsDirectKarloPay = hasCost && !isOfflineOrRequestHold;

      final walletState = ref.read(karloPayWalletProvider);
      final savedCards =
          ref.read(karloPayCardsProvider).valueOrNull ?? const <KarloPaySavedCard>[];
      final activeSavedCard = _resolveActiveSavedCard(savedCards);
      final useSavedCard = wantsDirectKarloPay &&
          _paymentMethod == 'card_saved' &&
          walletState.isSessionValid &&
          activeSavedCard != null;

      if (wantsDirectKarloPay) {
        if (!_canPayDirectly()) {
          throw Exception(
            'Tu cuenta no tiene permiso para pagar con tarjeta en la app. Solicita el pago al titular o paga en caja/kiosco.',
          );
        }
        if (_paymentMethod == 'card_saved' &&
            (!walletState.isSessionValid || activeSavedCard == null)) {
          throw Exception(
            'Selecciona una tarjeta guardada tras verificar tu código de WhatsApp, o llena los datos de tu tarjeta abajo.',
          );
        }
        if (useSavedCard) {
          final savedCvv =
              _savedCardCvvCtrl.text.replaceAll(RegExp(r'\D'), '');
          final minLen = activeSavedCard.expectedCvvLength;
          if (savedCvv.length < minLen) {
            throw Exception(
              'Ingresa el CVV obligatorio de $minLen dígitos de tu tarjeta ${activeSavedCard.maskedSummary}.',
            );
          }
        } else {
          final cleanDigits =
              _cardNumberCtrl.text.replaceAll(RegExp(r'\D'), '');
          final holder = _cardHolderCtrl.text.trim();
          final mm = _expMonthCtrl.text.replaceAll(RegExp(r'\D'), '');
          final yy = _expYearCtrl.text.replaceAll(RegExp(r'\D'), '');
          final cvv = _cvvCtrl.text.replaceAll(RegExp(r'\D'), '');

          if (cleanDigits.length < 15) {
            throw Exception('Ingresa los 15 o 16 dígitos de tu tarjeta.');
          }
          if (!KarloPaySavedCard.isLuhnValid(cleanDigits)) {
            throw Exception(
              'El número de tarjeta no es válido. Revisa los dígitos e intenta de nuevo.',
            );
          }
          if (holder.isEmpty) {
            throw Exception('Ingresa el nombre del titular de la tarjeta.');
          }
          if (yy.length != 2 || !KarloPaySavedCard.isExpiryValid(mm, yy)) {
            throw Exception(
              'Ingresa una fecha de vencimiento vigente (MM y AA de 2 dígitos).',
            );
          }
          if (cvv.length != 3) {
            throw Exception('Ingresa los 3 dígitos del código de seguridad (CVV).');
          }
          if (_saveNewCardForFuture && !walletState.canSaveNewCard) {
            throw Exception(
              'Para guardar esta tarjeta en tu Phone Wallet, primero valida el código de WhatsApp de guardado.',
            );
          }
        }
      }

      final firstDate = _resolveFirstSessionDate();
      final fechaSesionIso = firstDate != null
          ? '${firstDate.year}-${firstDate.month.toString().padLeft(2, '0')}-${firstDate.day.toString().padLeft(2, '0')}'
          : null;
      final peopleCount = beneficiaries.length;
      final selectedPkg = _packages[_selectedPackageIdx];
      final selectedPlanId = selectedPkg['id'] as int?;
      final selectedNumClases = selectedPkg['num_clases'] as int?;
      final selectedVigenciaDias = selectedPkg['vigencia_dias'] as int?;
      final pkgBaseTotal = (selectedPkg['total'] as num).toDouble();
      final pkgTotal = pkgBaseTotal * peopleCount;
      final baseSummary = selectedPkg['summary'] as String? ?? 'una clase';
      final pkgSummary = peopleCount > 1
          ? '$baseSummary · $peopleCount personas'
          : baseSummary;

      final needsSeat = widget.group.requiereSeleccionLugares;
      final inscritosPayload = <Map<String, dynamic>>[];
      for (int i = 0; i < beneficiaries.length; i++) {
        final b = beneficiaries[i];
        final assignedSeat =
            needsSeat && i < _selectedLugares.length ? _selectedLugares[i] : null;
        inscritosPayload.add({
          'beneficiary_name': b.rawName,
          'beneficiary_socio_id': b.id.toString(),
          if (assignedSeat != null) 'lugar': assignedSeat,
        });
      }

      final primaryBeneficiary = beneficiaries.first;
      final primarySeat =
          needsSeat && _selectedLugares.isNotEmpty ? _selectedLugares.first : null;

      final paymentMode = !hasCost
          ? 'free'
          : (_paymentMethod == 'kiosk'
              ? 'kiosk'
              : (_paymentMethod == 'titular_request'
                  ? 'titular_request'
                  : 'card'));

      // No crear ni apartar orden de venta hasta el instante en que el socio confirma "Pagar" o "Apartar".
      // Si en un intento previo de este mismo formulario falló únicamente el banco (ej. CVV equivocado), reutilizar la sesión abierta.
      Map<String, dynamic>? responseData = _pendingEnrollmentData;
      if (responseData == null) {
        responseData =
            await ref.read(activitiesProvider.notifier).inscribirActividad(
                  widget.session.equipo.id,
                  widget.session.horario?.id,
                  primaryBeneficiary.rawName,
                  primaryBeneficiary.id.toString(),
                  lugar: primarySeat,
                  inscritos: inscritosPayload,
                  fechaSesion: fechaSesionIso,
                  planId: hasCost ? selectedPlanId : null,
                  numClases: hasCost ? selectedNumClases : null,
                  vigenciaDias: hasCost ? selectedVigenciaDias : null,
                  montoTotal: hasCost ? pkgTotal : null,
                  resumenPaquete: hasCost ? pkgSummary : null,
                  paymentMode: paymentMode,
                  refreshCatalog: !wantsDirectKarloPay,
                );
        _pendingEnrollmentData = responseData;
      }

      final paymentMap = responseData?['payment'] is Map
          ? Map<String, dynamic>.from(responseData!['payment'] as Map)
          : null;
      final checkoutToken = paymentMap?['checkout_token']?.toString();

      // Si eligió cobro directo con KarloPay, procesar el cargo contra /api/checkout/process
      String? paidCardSummary;
      String? authorizationCode;
      if (wantsDirectKarloPay) {
        if (checkoutToken == null || checkoutToken.isEmpty) {
          throw Exception('No se pudo inicializar la sesión de pago con KarloPay.');
        }

        final karloOrderId = int.tryParse(
          paymentMap?['karlopay_order_id']?.toString() ?? '',
        );
        final orderNumberRef = paymentMap?['linea_captura']?.toString();

        Map<String, dynamic> chargeResult;
        if (useSavedCard) {
          final savedCvv =
              _savedCardCvvCtrl.text.replaceAll(RegExp(r'\D'), '');
          try {
            chargeResult = await ref
                .read(karloPaySdkServiceProvider)
                .chargeSavedCardAndReconcile(
                  checkoutToken: checkoutToken,
                  karloOrderId: karloOrderId,
                  orderNumber: orderNumberRef,
                  savedCardId: activeSavedCard.numericId,
                  methodPayment: activeSavedCard.methodPayment,
                  formatPayment: activeSavedCard.formatPayment,
                  bankFees: activeSavedCard.bankFees,
                  cardHolder: activeSavedCard.cardHolder,
                  securityCode: savedCvv,
                );
          } finally {
            _savedCardCvvCtrl.clear();
          }
          paidCardSummary = activeSavedCard.maskedSummary;
        } else {
          final cleanDigits =
              _cardNumberCtrl.text.replaceAll(RegExp(r'\D'), '');
          final holder = _cardHolderCtrl.text.trim().toUpperCase();
          final mm =
              _expMonthCtrl.text.replaceAll(RegExp(r'\D'), '').padLeft(2, '0');
          final rawYear = _expYearCtrl.text.replaceAll(RegExp(r'\D'), '');
          final yy = rawYear.length > 2
              ? rawYear.substring(rawYear.length - 2)
              : rawYear.padLeft(2, '0');
          final yyyy = rawYear.length == 2 ? '20$rawYear' : rawYear;
          final cvv = _cvvCtrl.text.replaceAll(RegExp(r'\D'), '');

          if (_saveNewCardForFuture && walletState.canSaveNewCard) {
            final saved =
                await ref.read(karloPayCardsProvider.notifier).saveNewCard(
                      cardNumberDigits: cleanDigits,
                      cardHolder: holder,
                      expMonth: mm,
                      expYearTwoDigits: yy,
                      securityCode: cvv,
                    );
            _selectedSavedCardId = saved.id;
          }

          try {
            chargeResult = await ref
                .read(activitiesProvider.notifier)
                .procesarPagoKarloPay(
                  checkoutToken: checkoutToken,
                  cardNumber: cleanDigits,
                  cardHolder: holder,
                  expirationMonth: mm,
                  expirationYear: yyyy,
                  securityCode: cvv,
                  methodPayment: _cardType,
                );
          } finally {
            // Limpiar datos sensibles de tarjeta de los controladores tras el intento de cobro (regla PCI SDK)
            _cvvCtrl.clear();
          }

          final brand = KarloPaySavedCard.detectBrand(cleanDigits);
          final last4 = cleanDigits.substring(cleanDigits.length - 4);
          final brandName = switch (brand) {
            'mastercard' => 'Mastercard',
            'visa' => 'Visa',
            'amex' => 'American Express',
            _ => 'Tarjeta',
          };
          paidCardSummary = '$brandName •••• $last4';
        }

        final rawAuth = chargeResult['authorization_code']?.toString().trim();
        if (rawAuth != null && rawAuth.isNotEmpty) {
          authorizationCode = rawAuth;
        }
        final confirmedPaymentId = chargeResult['payment_id'];
        if (confirmedPaymentId == null &&
            (authorizationCode == null || authorizationCode.isEmpty)) {
          throw Exception(
            'No se recibió confirmación bancaria del pago. Verifica los datos de tu tarjeta e intenta nuevamente.',
          );
        }
        // Actualizar el catálogo en segundo plano sin bloquear la pantalla de confirmación bancaria
        unawaited(ref.read(activitiesProvider.notifier).fetchActivities());
      }

      ref.invalidate(familyAgendaProvider);

      if (!mounted) return;

      final lineaCaptura =
          paymentMap?['linea_captura']?.toString() ?? '4821 0937';
      final profile = ref.read(profileProvider).valueOrNull;
      final memberNumber = profile?.entityid ??
          ref.read(authProvider)?.membershipNumber ??
          '1045701';

      final cleanActivity = ClFormatters.activityName(widget.activity.nombre);
      final rawClub = (widget.activity.clubName ?? 'Centro Libanés')
          .replaceAll('Centro Libanés - ', '')
          .trim();
      final rawPlace = widget.session.horario?.areaName?.trim().isNotEmpty ==
              true
          ? widget.session.horario!.areaName!
          : (widget.session.horario?.lugar?.trim().isNotEmpty == true
              ? widget.session.horario!.lugar!
              : rawClub);
      final cleanLocation = ClFormatters.location(rawPlace, unit: rawClub);

      final startTime = widget.session.horario != null &&
              widget.session.horario!.horaInicio.length >= 5
          ? widget.session.horario!.horaInicio.substring(0, 5)
          : null;
      final endTime = widget.session.horario != null &&
              widget.session.horario!.horaFin.length >= 5
          ? widget.session.horario!.horaFin.substring(0, 5)
          : null;

      final firstClassLabel = _formatFirstClassDateLabel(firstDate, startTime);
      final naturalDays = _formatNaturalDays(widget.session.weekdays);

      final allCleanNames = beneficiaries.map((b) => b.cleanName).toList();
      final joinedNames = allCleanNames.join(', ');
      final isSelfOnly =
          beneficiaries.length == 1 && beneficiaries.first.isTitular;
      final seatsSummaryLabel = _selectedLugares.isEmpty
          ? null
          : (_selectedLugares.length == 1
              ? '$_seatWord ${_selectedLugares.first}'
              : '$_seatWordPlural ${_selectedLugares.join(", ")}');
      final rawInsIds = responseData?['inscripcion_ids'];
      final List<int> allInsIds = rawInsIds is List
          ? rawInsIds.map((e) => int.tryParse(e.toString())).whereType<int>().toList()
          : (responseData?['inscripcion_id'] != null
              ? [responseData!['inscripcion_id'] as int]
              : const []);

      // Si eligió pedir pago al titular (3.14)
      if (hasCost && _paymentMethod == 'titular_request') {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => _PaymentRequestPreviewScreen(
              requesterName: joinedNames,
              titularName: titularName ?? 'Titular',
              activityName: cleanActivity,
              seatLabel: seatsSummaryLabel,
              whenLabel: startTime != null && endTime != null
                  ? '${firstDate != null ? ClFormatters.friendlyDate(firstDate) : "Próxima sesión"} · $startTime a $endTime'
                  : widget.session.title,
              costLabel:
                  '\$${pkgTotal.toStringAsFixed(0)} · $pkgSummary',
              amountFormatted: '\$${pkgTotal.toStringAsFixed(0)}',
            ),
          ),
        );
        return;
      }

      // Si eligió apartar para pagar en caja o kiosco (3.12)
      if (hasCost && _paymentMethod == 'kiosk') {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => _HeldSpotKioskScreen(
              inscripcionId: responseData?['inscripcion_id'] as int?,
              inscripcionIds: allInsIds,
              checkoutToken: checkoutToken,
              seatWord: _selectedLugares.length > 1 ? _seatWordPlural : _seatWord,
              seatNumber: _selectedLugares.isNotEmpty
                  ? _selectedLugares.join(', ')
                  : null,
              lineaCaptura: lineaCaptura,
              memberNumber: memberNumber,
              amount: pkgTotal,
              activityName: cleanActivity,
              bannerUrl:
                  ApiEndpoints.resolveMediaUrl(widget.activity.bannerUrl),
              scheduleDaysNatural: naturalDays,
              startTime: startTime,
              location: cleanLocation,
              firstClassLabel: firstClassLabel,
              beneficiaryName: joinedNames,
              beneficiariesList: allCleanNames,
              isSelfOnly: isSelfOnly,
            ),
          ),
        );
        return;
      }

      if (hasCost && (paidCardSummary == null || paidCardSummary.isEmpty)) {
        throw Exception(
          'Debes completar los datos de tu tarjeta y el código CVV para confirmar el pago.',
        );
      }

      // Pantalla 3.6 Inscripción lista / 3.11 Pago listo
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => _EnrollmentSuccessScreen(
            activityName: cleanActivity,
            bannerUrl: ApiEndpoints.resolveMediaUrl(widget.activity.bannerUrl),
            scheduleDaysNatural: naturalDays,
            startTime: startTime,
            location: cleanLocation,
            firstClassLabel: firstClassLabel,
            beneficiaries: allCleanNames,
            isSelfOnly: isSelfOnly,
            selectedLugar: seatsSummaryLabel,
            paidAmount: hasCost ? pkgTotal : null,
            paidCardSummary: paidCardSummary,
            authorizationCode: authorizationCode,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        final rawErr = e.toString().replaceFirst('Exception: ', '').trim();
        final errMsg = rawErr.isNotEmpty
            ? rawErr
            : 'Revisa tu conexión e intenta de nuevo.';
        setState(() {
          _enrollmentError = errMsg;
        });
        ToastAlerts.showError(context, errMsg);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  DateTime? _resolveFirstSessionDate() {
    final now = DateTime.now();
    final nowHm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final endHm = widget.session.horario != null &&
            widget.session.horario!.horaFin.length >= 5
        ? widget.session.horario!.horaFin.substring(0, 5)
        : '23:59';

    if (widget.sessionDate != null) {
      final sd = widget.sessionDate!;
      final isToday =
          sd.year == now.year && sd.month == now.month && sd.day == now.day;
      if (!isToday || nowHm.compareTo(endHm) < 0) {
        return sd;
      }
    }
    if (widget.session.weekdays.isEmpty) return null;
    final wd = widget.session.weekdays.first;
    for (int i = 0; i < 8; i++) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      if (d.weekday == wd) {
        if (i == 0 && nowHm.compareTo(endHm) >= 0) continue;
        return d;
      }
    }
    return null;
  }

  static String? _formatFirstClassDateLabel(DateTime? d, String? startTime) {
    if (d == null) return null;
    const days = [
      '',
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    const months = [
      '',
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final base = '${days[d.weekday]} ${d.day} de ${months[d.month]}';
    return startTime != null ? '$base · $startTime' : base;
  }

  static String? _formatNaturalDays(List<int> weekdays) {
    if (weekdays.isEmpty) return null;
    const full = [
      '',
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    final sorted = weekdays.where((w) => w >= 1 && w <= 7).toSet().toList()
      ..sort();
    if (sorted.isEmpty) return null;
    if (sorted.length == 1) return full[sorted.first];
    final names = sorted.map((w) => full[w]).toList();
    return '${names.sublist(0, names.length - 1).join(', ')} y ${names.last}';
  }

  void _goBackStage() {
    if (_stageIndex > 0) {
      setState(() {
        _enrollmentError = null;
        _stageIndex--;
      });
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    final currentStage = _stages[_stageIndex];
    final totalSteps = _stages.length;
    final currentStepNum = _stageIndex + 1;
    final hasCost = widget.activity.tieneCosto &&
        ((widget.activity.monto ?? 0) > 0 || widget.activity.planes.isNotEmpty);

    final members = _buildFamilyMembers();
    final selectedMembers = _getSelectedMembers(members);
    final selectedCount = selectedMembers.length;
    final titularName =
        members.where((m) => m.isTitular).firstOrNull?.cleanName ?? 'Titular';

    final cleanActName = ClFormatters.activityName(widget.activity.nombre);
    final startStr = widget.session.horario != null &&
            widget.session.horario!.horaInicio.length >= 5
        ? widget.session.horario!.horaInicio.substring(0, 5)
        : '';

    String topTitle = 'Inscripción';
    if (hasCost) {
      if (currentStage == _WizardStage.reviewConfirm) {
        topTitle = 'Pago';
      } else {
        final dateHint = widget.sessionDate != null
            ? ClFormatters.friendlyDate(widget.sessionDate!)
            : '';
        topTitle = [
          cleanActName.split(' ').first,
          if (dateHint.isNotEmpty || startStr.isNotEmpty)
            '${dateHint.isNotEmpty ? "$dateHint " : ""}$startStr'.trim(),
        ].join(' · ');
      }
    }

    // Determinar botón inferior según la etapa actual
    String ctaLabel = 'Continuar';
    bool ctaEnabled = true;
    VoidCallback? onCtaTap;
    final requiredSeats = selectedCount > 0 ? selectedCount : 1;

    switch (currentStage) {
      case _WizardStage.beneficiary:
        ctaLabel = selectedCount > 1
            ? 'Continuar ($selectedCount personas)'
            : 'Continuar';
        ctaEnabled = selectedCount > 0;
        onCtaTap = ctaEnabled
            ? () => setState(() {
                  _syncSelectedLugaresCap(selectedCount);
                  _stageIndex++;
                })
            : null;
        break;
      case _WizardStage.seat:
        ctaEnabled = _selectedLugares.length == requiredSeats;
        if (ctaEnabled) {
          ctaLabel = 'Continuar';
        } else {
          final faltan = requiredSeats - _selectedLugares.length;
          ctaLabel = faltan == 1
              ? 'Elige 1 $_seatWord más'
              : 'Elige $faltan $_seatWordPlural';
        }
        onCtaTap = ctaEnabled
            ? () => setState(() => _stageIndex++)
            : null;
        break;
      case _WizardStage.packageChoice:
        final pkgTotalNum =
            ((_packages[_selectedPackageIdx]['total'] as num).toDouble()) *
                requiredSeats;
        final pkgTotal = pkgTotalNum.toStringAsFixed(0);
        ctaLabel = 'Continuar · \$$pkgTotal';
        ctaEnabled = selectedCount > 0;
        onCtaTap = ctaEnabled
            ? () => setState(() => _stageIndex++)
            : null;
        break;
      case _WizardStage.reviewConfirm:
        final pkgTotalNum =
            ((_packages[_selectedPackageIdx]['total'] as num).toDouble()) *
                requiredSeats;
        final pkgTotal = pkgTotalNum.toStringAsFixed(0);
        final canPayHere = _canPayDirectly();
        final walletForCta = ref.watch(karloPayWalletProvider);
        final cardsAsyncForCta = ref.watch(karloPayCardsProvider);
        final isCardFlow = hasCost &&
            canPayHere &&
            _paymentMethod != 'kiosk' &&
            _paymentMethod != 'titular_request';
        final needsWalletVerification =
            isCardFlow && !walletForCta.isSessionValid;

        if (_enrollmentError != null && !needsWalletVerification) {
          ctaLabel = 'Intentar de nuevo';
        } else if (hasCost) {
          if (_paymentMethod == 'kiosk') {
            ctaLabel = requiredSeats > 1
                ? 'Apartar $_seatWordPlural'
                : 'Apartar mi $_seatWord';
          } else if (_paymentMethod == 'titular_request' || !canPayHere) {
            final titularFirst = titularName.split(' ').first;
            ctaLabel = 'Enviar solicitud a $titularFirst';
          } else if (needsWalletVerification) {
            ctaLabel = 'Verifica tu celular para continuar';
          } else if (cardsAsyncForCta.isLoading) {
            ctaLabel = 'Consultando tarjetas...';
          } else {
            ctaLabel = 'Pagar \$$pkgTotal';
          }
        } else {
          ctaLabel = selectedCount > 1
              ? 'Confirmar $selectedCount inscripciones'
              : 'Confirmar inscripción';
        }
        ctaEnabled = selectedCount > 0 &&
            !_isSubmitting &&
            !needsWalletVerification &&
            !(isCardFlow && cardsAsyncForCta.isLoading);
        onCtaTap = ctaEnabled
            ? () {
                if (hasCost &&
                    _paymentMethod != 'kiosk' &&
                    _paymentMethod != 'titular_request' &&
                    !canPayHere) {
                  _showNoPaymentPermissionSheet(selectedMembers, titularName);
                } else {
                  _submitEnrollment(selectedMembers, titularName: titularName);
                }
              }
            : null;
        break;
    }

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(ClTokens.topAppBarHeight),
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: ClTokens.topAppBarHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ClTokens.space3,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: ClTokens.minTouchTarget,
                        height: ClTokens.minTouchTarget,
                        child: IconButton(
                          icon: Icon(
                            _stageIndex == 0
                                ? Icons.close_rounded
                                : Icons.arrow_back_rounded,
                            color: cs.onSurface,
                          ),
                          tooltip: _stageIndex == 0 ? 'Cerrar' : 'Regresar',
                          onPressed: _goBackStage,
                        ),
                      ),
                      const SizedBox(width: ClTokens.space2),
                      Expanded(
                        child: Text(
                          topTitle,
                          style: tt.titleMedium?.copyWith(color: cs.onSurface),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    ClTokens.marginCompact,
                    ClTokens.space2,
                    ClTokens.marginCompact,
                    ClTokens.space7,
                  ),
                  child: ResponsiveContainer(
                    padding: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Barra de progreso segmentada (3 segmentos horizontales en primary, como en 3.4 / 3.5 / 3.8–3.10)
                        _SegmentedProgressBar(
                          currentStep: currentStepNum,
                          totalSteps: totalSteps,
                        ),
                        const SizedBox(height: ClTokens.space3),
                        Text(
                          'Paso $currentStepNum de $totalSteps',
                          style: tt.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: ClTokens.space3),

                        if (currentStage == _WizardStage.seat)
                          _buildSeatStage(context, selectedMembers),

                        if (currentStage == _WizardStage.beneficiary)
                          _buildBeneficiaryStage(
                            context,
                            members,
                            cleanActName,
                          ),

                        if (currentStage == _WizardStage.packageChoice)
                          _buildPackageStage(
                            context,
                            members,
                            selectedMembers,
                          ),

                        if (currentStage == _WizardStage.reviewConfirm)
                          _buildReviewConfirmStage(
                            context,
                            selectedMembers,
                            cleanActName,
                            hasCost,
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Barra inferior con botón principal de acción
              Container(
                padding: EdgeInsets.fromLTRB(
                  ClTokens.marginCompact,
                  ClTokens.space3,
                  ClTokens.marginCompact,
                  MediaQuery.of(context).padding.bottom + ClTokens.space4,
                ),
                child: ResponsiveContainer(
                  padding: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (currentStage == _WizardStage.reviewConfirm &&
                          _enrollmentError != null) ...[
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: ClTokens.space3),
                          child: ClBanner(
                            title: hasCost
                                ? 'Pago rechazado · No se realizó ningún cargo'
                                : 'No pudimos guardar tu inscripción',
                            message: _enrollmentError!,
                            variant: ClBannerVariant.error,
                          ),
                        ),
                      ],
                      if (currentStage == _WizardStage.seat &&
                          _selectedLugares.isNotEmpty) ...[
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: ClTokens.space3),
                          child: Text(
                            _selectedLugares.length == 1
                                ? '${_seatWord[0].toUpperCase()}${_seatWord.substring(1)} ${_selectedLugares.first} seleccionada (${_selectedLugares.length}/$requiredSeats)'
                                : '${_seatWordPlural[0].toUpperCase()}${_seatWordPlural.substring(1)} seleccionadas: ${_selectedLugares.join(", ")} (${_selectedLugares.length}/$requiredSeats)',
                            textAlign: TextAlign.center,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                      SizedBox(
                        height: ClTokens.buttonHeight,
                        child: FilledButton(
                          onPressed: onCtaTap,
                          child: _isSubmitting
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: cs.onPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      hasCost ? 'Procesando...' : 'Inscribiendo...',
                                    ),
                                  ],
                                )
                              : Text(ctaLabel),
                        ),
                      ),
                      if (currentStage == _WizardStage.reviewConfirm &&
                          hasCost &&
                          _paymentMethod != 'kiosk') ...[
                        const SizedBox(height: ClTokens.space2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: cl.accent,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Pago seguro. El recibo te llega por correo.',
                                textAlign: TextAlign.center,
                                style: tt.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── 3.8 Elige tu lugar / cama (soporta 1 o varias personas) ───────────────
  Widget _buildSeatStage(
    BuildContext context,
    List<_BeneficiaryEntry> selectedMembers,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final h = widget.session.horario;
    final plano = _resolveEffectiveWizardPlano();
    final ocupados = h != null
        ? _ActivitySubscriptionViewState._occupiedSeatsForDate(
            h,
            widget.sessionDate,
          )
        : widget.session.equipo.lugaresOcupados;
    final planoActiveSeats = plano != null
        ? plano.posiciones
            .where((p) => p.isActive && p.tipo == 'lugar')
            .length
        : 0;
    final cupoMax = (h?.cupoMaximo != null && h!.cupoMaximo! > 0)
        ? h.cupoMaximo!
        : (planoActiveSeats > 0
            ? planoActiveSeats
            : ((widget.group.cupoDisponible != null &&
                    widget.group.cupoDisponible! > 0)
                ? widget.group.cupoDisponible!
                : 10));
    final requiredCount = selectedMembers.isNotEmpty ? selectedMembers.length : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          requiredCount > 1
              ? 'Elige $requiredCount $_seatWordPlural'
              : 'Elige tu $_seatWord',
          style: tt.headlineLarge?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space2),
        Text(
          requiredCount > 1
              ? 'Toca $requiredCount $_seatWordPlural libres (una para cada integrante). Te las guardamos mientras terminas.'
              : 'Toca una $_seatWord libre. Te la guardamos mientras terminas.',
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        if (requiredCount > 1) ...[
          const SizedBox(height: ClTokens.space4),
          Wrap(
            spacing: ClTokens.space2,
            runSpacing: ClTokens.space2,
            children: List.generate(selectedMembers.length, (idx) {
              final m = selectedMembers[idx];
              final assignedSeat =
                  idx < _selectedLugares.length ? _selectedLugares[idx] : null;
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ClTokens.space3,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: assignedSeat != null
                      ? cs.primary.withValues(alpha: 0.12)
                      : cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(ClTokens.radiusFull),
                  border: Border.all(
                    color: assignedSeat != null ? cs.primary : cs.outlineVariant,
                  ),
                ),
                child: Text(
                  assignedSeat != null
                      ? '${m.cleanName.split(" ").first} · $assignedSeat'
                      : '${m.cleanName.split(" ").first} · pendiente',
                  style: tt.labelSmall?.copyWith(
                    color: assignedSeat != null ? cs.primary : cs.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }),
          ),
        ],
        const SizedBox(height: ClTokens.space5),
        ClCard(
          padding: const EdgeInsets.all(ClTokens.space6),
          child: Column(
            children: [
              // Píldora superior INSTRUCTORA / PROFESOR (Hood 3.8)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(ClTokens.radiusFull),
                ),
                child: Text(
                  'INSTRUCTOR',
                  style: context.clType.eyebrow.copyWith(
                    color: cs.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(height: ClTokens.space6),

              if (plano != null && plano.posiciones.isNotEmpty)
                _buildPlanoMatrix(context, plano, ocupados, requiredCount)
              else
                _buildNumericSeatsGrid(context, cupoMax, ocupados, requiredCount),

              const SizedBox(height: ClTokens.space6),
              // Leyenda inferior: Libre · Ocupada · La tuya (Hood 3.8)
              Wrap(
                spacing: ClTokens.space5,
                runSpacing: ClTokens.space2,
                alignment: WrapAlignment.center,
                children: [
                  _SeatLegendDot(
                    label: 'Libre',
                    fill: cs.surfaceContainerLow,
                    borderColor: cs.outline,
                  ),
                  _SeatLegendDot(
                    label: 'Ocupado',
                    fill: cs.surfaceContainerHigh,
                    borderColor: Colors.transparent,
                  ),
                  _SeatLegendDot(
                    label: requiredCount > 1 ? 'Seleccionados' : 'El tuyo',
                    fill: cs.primary,
                    borderColor: cs.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlanoMatrix(
    BuildContext context,
    ActivityAreaPlanoModel plano,
    List<String> ocupados,
    int requiredCount,
  ) {
    final hasSeatsCol0 = plano.posiciones.any(
      (p) =>
          p.columnaIndex == 0 &&
          p.tipo != 'instructor' &&
          p.tipo != 'vacio' &&
          p.isActive,
    );
    final visibleCols = List<int>.generate(plano.columnas, (c) => c)
        .where((c) => c != 0 || hasSeatsCol0)
        .toList();
    if (visibleCols.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final colCount = visibleCols.length;
        const gap = 8.0;
        final totalGaps = gap * (colCount - 1);
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 300.0;
        final cellWidth =
            ((availableWidth - totalGaps) / colCount).clamp(38.0, 56.0);
        final cellHeight = (cellWidth * 1.24).clamp(52.0, 68.0);

        return Column(
          children: List.generate(plano.filas, (filaIdx) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: filaIdx == plano.filas - 1 ? 0 : 10,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int idx = 0; idx < visibleCols.length; idx++) ...[
                    if (idx > 0) const SizedBox(width: gap),
                    Builder(
                      builder: (_) {
                        final colIdx = visibleCols[idx];
                        final pos = plano.posiciones
                            .where((p) =>
                                p.filaIndex == filaIdx &&
                                p.columnaIndex == colIdx)
                            .firstOrNull;

                        if (pos == null ||
                            !pos.isActive ||
                            pos.tipo == 'vacio' ||
                            pos.tipo == 'instructor') {
                          return SizedBox(width: cellWidth, height: cellHeight);
                        }

                        final label = pos.etiqueta;
                        final occupied = ocupados.contains(label);
                        final selected = _selectedLugares.contains(label);

                        return _SeatPillCell(
                          label: label,
                          width: cellWidth,
                          height: cellHeight,
                          isOccupied: occupied,
                          isSelected: selected,
                          onTap: occupied
                              ? null
                              : () =>
                                  _toggleSeatSelection(label, requiredCount),
                        );
                      },
                    ),
                  ],
                ],
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildNumericSeatsGrid(
    BuildContext context,
    int count,
    List<String> ocupados,
    int requiredCount,
  ) {
    final safeCount = count.clamp(1, 30);
    return Wrap(
      spacing: 10,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: List.generate(safeCount, (idx) {
        final label = '${idx + 1}';
        final occupied = ocupados.contains(label);
        final selected = _selectedLugares.contains(label);
        return _SeatPillCell(
          label: label,
          isOccupied: occupied,
          isSelected: selected,
          onTap: occupied
              ? null
              : () => _toggleSeatSelection(label, requiredCount),
        );
      }),
    );
  }

  // ── 3.4 ¿Para quién es? (Selección de 1 o varias personas) ────────────────
  Widget _buildBeneficiaryStage(
    BuildContext context,
    List<_BeneficiaryEntry> members,
    String cleanActName,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿Para quién es?',
          style: tt.headlineLarge?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space2),
        Text(
          members.length > 1
              ? '$cleanActName · ${widget.session.title}\nSelecciona a una o más personas para inscribir.'
              : '$cleanActName · ${widget.session.title}',
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: ClTokens.space5),
        ClCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < members.length; i++) ...[
                if (i > 0) Divider(color: cs.outlineVariant, height: 1),
                Builder(builder: (context) {
                  final m = members[i];
                  final reason = _ineligibilityReason(m);
                  final eligible = reason == null;
                  final selected =
                      _selectedBeneficiaryIds.contains(m.id) && eligible;

                  return Container(
                    decoration: selected
                        ? BoxDecoration(
                            borderRadius: BorderRadius.vertical(
                              top: i == 0
                                  ? const Radius.circular(
                                      ClTokens.radiusLargeIncreased)
                                  : Radius.zero,
                              bottom: i == members.length - 1
                                  ? const Radius.circular(
                                      ClTokens.radiusLargeIncreased)
                                  : Radius.zero,
                            ),
                            border: Border.all(color: cs.primary, width: 2),
                          )
                        : null,
                    child: InkWell(
                      onTap: eligible
                          ? () => _toggleBeneficiarySelection(m)
                          : null,
                      borderRadius: BorderRadius.circular(
                        ClTokens.radiusLargeIncreased,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ClTokens.space5,
                          vertical: ClTokens.space5,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: !eligible
                                    ? cs.onSurface.withValues(alpha: 0.25)
                                    : (selected
                                        ? cs.primary
                                        : cs.onSurfaceVariant),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: ClTokens.space4),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.cleanName,
                                    style: tt.titleSmall?.copyWith(
                                      color: eligible
                                          ? cs.onSurface
                                          : cs.onSurface
                                              .withValues(alpha: 0.38),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    m.roleLabel,
                                    style: tt.bodySmall?.copyWith(
                                      color: eligible
                                          ? cs.onSurfaceVariant
                                          : cs.onSurfaceVariant
                                              .withValues(alpha: 0.5),
                                    ),
                                  ),
                                  if (reason != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      reason,
                                      style: tt.bodySmall?.copyWith(
                                        color: cs.onSurfaceVariant
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ── 3.9 ¿Cómo la pagas? (Actividades con costo) ───────────────────────────
  Widget _buildPackageStage(
    BuildContext context,
    List<_BeneficiaryEntry> members,
    List<_BeneficiaryEntry> selectedMembers,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final count = selectedMembers.isNotEmpty ? selectedMembers.length : 1;
    final namesSummary = selectedMembers.length == 1
        ? (selectedMembers.first.isTitular
            ? '${selectedMembers.first.cleanName} · tú'
            : selectedMembers.first.cleanName)
        : '${selectedMembers.length} personas · ${selectedMembers.map((m) => m.cleanName.split(" ").first).join(", ")}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿Cómo la pagas?',
          style: tt.headlineLarge?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space5),
        // Selector compacto de Para quién es con acción "Cambiar" (Hood 3.9)
        if (selectedMembers.isNotEmpty) ...[
          ClCard(
            padding: EdgeInsets.zero,
            child: ClListItem(
              icon: count > 1
                  ? Icons.groups_outlined
                  : Icons.person_outline_rounded,
              overline: 'Para',
              title: namesSummary,
              actionLabel: members.length > 1 ? 'Cambiar' : null,
              onTap: members.length > 1
                  ? () => _openBeneficiaryPickerSheet(members)
                  : null,
            ),
          ),
          const SizedBox(height: ClTokens.space4),
        ],

        // Tarjeta de opciones: 1 clase, Paquete de 5, Paquete de 10
        ClCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < _packages.length; i++) ...[
                if (i > 0) Divider(color: cs.outlineVariant, height: 1),
                Builder(builder: (context) {
                  final pkg = _packages[i];
                  final selected = _selectedPackageIdx == i;
                  final perPersonAmount = (pkg['total'] as num).toDouble();
                  final totalForGroup = perPersonAmount * count;
                  final totalStr = '\$${totalForGroup.toStringAsFixed(0)}';
                  final baseSub = pkg['subtitle'] as String;
                  final subText = count > 1
                      ? '\$${perPersonAmount.toStringAsFixed(0)} por persona ($count personas) · $baseSub'
                      : baseSub;

                  return Container(
                    decoration: selected
                        ? BoxDecoration(
                            borderRadius: BorderRadius.vertical(
                              top: i == 0
                                  ? const Radius.circular(
                                      ClTokens.radiusLargeIncreased)
                                  : Radius.zero,
                              bottom: i == _packages.length - 1
                                  ? const Radius.circular(
                                      ClTokens.radiusLargeIncreased)
                                  : Radius.zero,
                            ),
                            border: Border.all(color: cs.primary, width: 2),
                          )
                        : null,
                    child: InkWell(
                      onTap: () => setState(() {
                        _resetPendingCheckoutDraft();
                        _selectedPackageIdx = i;
                      }),
                      borderRadius: BorderRadius.circular(
                        ClTokens.radiusLargeIncreased,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(ClTokens.space5),
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: selected
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                              size: 22,
                            ),
                            const SizedBox(width: ClTokens.space4),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pkg['title'] as String,
                                    style: tt.titleSmall
                                        ?.copyWith(color: cs.onSurface),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subText,
                                    style: tt.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: ClTokens.space3),
                            Text(
                              totalStr,
                              style: tt.titleSmall?.copyWith(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ── 3.5 Revisa y confirma / 3.10 Revisa y paga (+ 7.3 Error) ──────────────
  Widget _buildReviewConfirmStage(
    BuildContext context,
    List<_BeneficiaryEntry> selectedMembers,
    String cleanActName,
    bool hasCost,
  ) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final count = selectedMembers.isNotEmpty ? selectedMembers.length : 1;
    final seatsSummary = _selectedLugares.isEmpty
        ? null
        : (_selectedLugares.length == 1
            ? '$_seatWord ${_selectedLugares.first}'
            : '$_seatWordPlural ${_selectedLugares.join(", ")}');
    final namesJoined = selectedMembers.map((m) => m.cleanName).join(', ');

    final rawClub = (widget.activity.clubName ?? 'Centro Libanés')
        .replaceAll('Centro Libanés - ', '')
        .trim();
    final rawPlace = widget.session.horario?.areaName?.trim().isNotEmpty == true
        ? widget.session.horario!.areaName!
        : (widget.session.horario?.lugar?.trim().isNotEmpty == true
            ? widget.session.horario!.lugar!
            : rawClub);
    final whereClean = ClFormatters.location(rawPlace, unit: rawClub);

    String? frequencyMeta;
    final daysCount = widget.session.weekdays.length;
    if (daysCount > 0) {
      String suffix = '';
      if (widget.activity.fechaFin != null) {
        final parsed = DateTime.tryParse(widget.activity.fechaFin!);
        if (parsed != null) {
          suffix = ', hasta el ${ClFormatters.shortDate(parsed)}';
        }
      }
      frequencyMeta =
          '$daysCount ${daysCount == 1 ? "clase" : "clases"} por semana$suffix';
    }

    if (hasCost) {
      final pkg = _packages[_selectedPackageIdx];
      final totalAmount = ((pkg['total'] as num).toDouble()) * count;
      final totalStr = '\$${totalAmount.toStringAsFixed(0)}';
      final holdLimitTime = TimeOfDay.fromDateTime(
        DateTime.now().add(const Duration(hours: 2)),
      );
      final holdTimeStr =
          '${holdLimitTime.hour.toString().padLeft(2, '0')}:${holdLimitTime.minute.toString().padLeft(2, '0')}';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Revisa y paga',
            style: tt.headlineLarge?.copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: ClTokens.space4),
          // Resumen compacto con precio (Hood 3.10)
          ClCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seatsSummary != null
                            ? '$cleanActName · $seatsSummary'
                            : cleanActName,
                        style: tt.titleSmall?.copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.session.title,
                        style: tt.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      if (selectedMembers.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Para $namesJoined · ${pkg['summary']}',
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                      if ((pkg['vigencia_dias'] as int?) != null &&
                          (pkg['vigencia_dias'] as int) > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          (pkg['num_clases'] as int? ?? 1) > 1
                              ? 'Reserva ${pkg['num_clases']} sesiones en este horario · puedes cambiar día, hora o $_seatWord dentro de ${pkg['vigencia_dias']} días'
                              : 'Vigencia de ${pkg['vigencia_dias']} días · puedes cambiar día, hora o $_seatWord desde Mis clases',
                          style: tt.bodySmall?.copyWith(
                            color: cl.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  totalStr,
                  style: context.clType.dataMedium.copyWith(
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: ClTokens.space6),
          Text(
            'FORMA DE PAGO',
            style: context.clType.eyebrow.copyWith(color: cl.accent),
          ),
          const SizedBox(height: ClTokens.space3),
          if (!_canPayDirectly()) ...[
            ClBanner(
              title: 'Tu cuenta requiere autorización para pagar con tarjeta',
              message:
                  'Puedes solicitar al titular de tu membresía que autorice el pago desde su app, o apartar tu $_seatWord para pagar en caja o kiosco.',
              variant: ClBannerVariant.info,
            ),
            const SizedBox(height: ClTokens.space3),
            ClCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _PaymentOptionTile(
                    selected: _paymentMethod == 'titular_request',
                    title: 'Solicitar pago al titular',
                    subtitle:
                        'Te guardamos tu $_seatWord hasta las $holdTimeStr mientras autoriza el pago',
                    trailingIcon: Icons.person_pin_rounded,
                    isTop: true,
                    onTap: () => setState(() {
                      _pendingEnrollmentData = null;
                      _paymentMethod = 'titular_request';
                    }),
                  ),
                  Divider(color: cs.outlineVariant, height: 1),
                  _PaymentOptionTile(
                    selected: _paymentMethod == 'kiosk',
                    title: 'En caja o kiosco',
                    subtitle: count > 1
                        ? 'Te guardamos los $_seatWordPlural hasta las $holdTimeStr'
                        : 'Te guardamos tu $_seatWord hasta las $holdTimeStr',
                    trailingIcon: Icons.storefront_outlined,
                    isBottom: true,
                    onTap: () => setState(() {
                      _resetPendingCheckoutDraft();
                      _paymentMethod = 'kiosk';
                    }),
                  ),
                ],
              ),
            ),
          ] else ...[
            ClCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _PaymentOptionTile(
                    selected: _paymentMethod == 'card_saved' ||
                        _paymentMethod == 'card_new',
                    title: 'Tarjeta bancaria (Karlo Pay)',
                    subtitle: 'Cargo inmediato con recibo digital',
                    trailingIcon: Icons.credit_card_rounded,
                    isTop: true,
                    onTap: () {
                      final wallet = ref.read(karloPayWalletProvider);
                      final cards =
                          ref.read(karloPayCardsProvider).valueOrNull ??
                              const [];
                      setState(() {
                        _resetPendingCheckoutDraft();
                        _paymentMethod =
                            (wallet.isSessionValid && cards.isNotEmpty)
                                ? 'card_saved'
                                : 'card_new';
                      });
                    },
                  ),
                  Divider(color: cs.outlineVariant, height: 1),
                  _PaymentOptionTile(
                    selected: _paymentMethod == 'kiosk',
                    title: 'En caja o kiosco',
                    subtitle: count > 1
                        ? 'Te guardamos los $_seatWordPlural hasta las $holdTimeStr'
                        : 'Te guardamos tu $_seatWord hasta las $holdTimeStr',
                    trailingIcon: Icons.storefront_outlined,
                    isBottom: true,
                    onTap: () => setState(() {
                      _resetPendingCheckoutDraft();
                      _paymentMethod = 'kiosk';
                    }),
                  ),
                ],
              ),
            ),
            if (_paymentMethod == 'card_saved' ||
                _paymentMethod == 'card_new') ...[
              const SizedBox(height: ClTokens.space5),
              _buildKarloPayCardSection(context, selectedMembers, totalStr),
            ],
          ],
        ],
      );
    }

    // Pantalla 3.5 Revisa y confirma (Sin costo) + Estado 7.3 Error
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Revisa y confirma',
          style: tt.headlineLarge?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space4),
        if (_enrollmentError != null) ...[
          ClBanner(
            title: 'No pudimos guardar tu inscripción',
            message: _enrollmentError!,
            variant: ClBannerVariant.error,
          ),
          const SizedBox(height: ClTokens.space4),
        ],
        ClCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ClListItem(
                icon: Icons.directions_run_rounded,
                overline: 'Actividad',
                title: seatsSummary != null
                    ? '$cleanActName · $seatsSummary'
                    : cleanActName,
              ),
              Divider(color: cs.outlineVariant, height: 1),
              ClListItem(
                icon: Icons.calendar_today_outlined,
                overline: 'Cuándo',
                title: widget.session.title,
                subtitle: frequencyMeta,
              ),
              Divider(color: cs.outlineVariant, height: 1),
              ClListItem(
                icon: Icons.location_on_outlined,
                overline: 'Dónde',
                title: whereClean,
              ),
              if (selectedMembers.isNotEmpty) ...[
                Divider(color: cs.outlineVariant, height: 1),
                ClListItem(
                  icon: count > 1
                      ? Icons.groups_outlined
                      : Icons.person_outline_rounded,
                  overline: 'Para',
                  title: namesJoined,
                ),
              ],
              Divider(color: cs.outlineVariant, height: 1),
              const ClListItem(
                icon: Icons.payments_outlined,
                overline: 'Costo',
                title: 'Sin costo',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKarloPayCardSection(
    BuildContext context,
    List<_BeneficiaryEntry> selectedMembers,
    String totalStr,
  ) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final walletState = ref.watch(karloPayWalletProvider);
    final savedCardsAsync = ref.watch(karloPayCardsProvider);
    final savedCards = savedCardsAsync.valueOrNull ?? const <KarloPaySavedCard>[];
    final activeSavedCard = _resolveActiveSavedCard(savedCards);
    final isVerified = walletState.isSessionValid;
    final hasUnlockedCards =
        isVerified && !savedCardsAsync.isLoading && savedCards.isNotEmpty;
    // Solo mostrar el formulario de NUEVA TARJETA después de haber verificado el número
    // en Karlo Pay: automáticamente si no tiene tarjetas guardadas, o si teniendo tarjetas
    // el socio tocó explícitamente "Usar o guardar otra tarjeta".
    final isUsingNewCard = isVerified &&
        !savedCardsAsync.isLoading &&
        (savedCards.isEmpty || _paymentMethod == 'card_new');

    if (!_walletPhoneSyncedFromProfile &&
        _walletPhoneCtrl.text.isEmpty &&
        walletState.phoneNumber.isNotEmpty) {
      _walletPhoneCtrl.text = walletState.phoneNumber;
      _walletPhoneSyncedFromProfile = true;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'TUS TARJETAS · KARLO PAY',
                style: context.clType.eyebrow.copyWith(color: cl.accent),
              ),
            ),
            if (walletState.isSessionValid)
              TextButton.icon(
                onPressed: savedCardsAsync.isLoading
                    ? null
                    : () {
                        _savedCardCvvCtrl.clear();
                        ref
                            .read(karloPayCardsProvider.notifier)
                            .fetchSavedCards();
                      },
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: ClTokens.space2,
                    vertical: 4,
                  ),
                  foregroundColor: cl.accent,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: Text(
                  'Actualizar',
                  style: tt.labelSmall?.copyWith(
                    color: cl.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: ClTokens.space2),

        // 1. Bloque de verificación Phone Wallet (celular + OTP WhatsApp) si aún no hay sesión activa
        if (!walletState.isSessionValid) ...[
          ClCard(
            padding: const EdgeInsets.all(ClTokens.space5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: cl.accentContainer,
                        borderRadius: BorderRadius.circular(ClTokens.radiusSmall),
                      ),
                      child: Icon(
                        Icons.phonelink_lock_rounded,
                        size: 19,
                        color: cl.accent,
                      ),
                    ),
                    const SizedBox(width: ClTokens.space3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tarjetas guardadas (Phone Wallet)',
                            style: tt.titleSmall?.copyWith(color: cs.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Verifica tu celular por WhatsApp para consultar y pagar con tus tarjetas guardadas.',
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ClTokens.space4),
                TextField(
                  controller: _walletPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (val) {
                    ref.read(karloPayWalletProvider.notifier).updatePhone(val);
                  },
                  decoration: InputDecoration(
                    labelText: 'Celular del socio (WhatsApp)',
                    hintText: '5512345678',
                    prefixText: '+52 ',
                    prefixIcon: const Icon(Icons.smartphone_rounded),
                    suffixIcon: walletState.isCheckingPhone
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : (walletState.hasCardsOnPhone == true
                            ? Tooltip(
                                message: 'Este número tiene tarjetas guardadas',
                                child: Icon(
                                  Icons.check_circle_rounded,
                                  color: cl.onSuccessContainer,
                                ),
                              )
                            : null),
                  ),
                ),
                if (walletState.hasCardsOnPhone != null) ...[
                  const SizedBox(height: ClTokens.space2),
                  Text(
                    walletState.hasCardsOnPhone == true
                        ? 'Encontramos tarjetas guardadas en este celular. Verifica tu código para listarlas.'
                        : 'Aún no hay tarjetas registradas en este celular. Verifica tu código para agregar tu tarjeta.',
                    style: tt.bodySmall?.copyWith(
                      color: walletState.hasCardsOnPhone == true
                          ? cl.accent
                          : cs.onSurfaceVariant,
                      fontWeight: walletState.hasCardsOnPhone == true
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ],
                const SizedBox(height: ClTokens.space3),
                OutlinedButton.icon(
                  onPressed: walletState.isSendingOtp
                      ? null
                      : () async {
                          _walletOtpCtrl.clear();
                          await ref
                              .read(karloPayWalletProvider.notifier)
                              .sendOtp(purpose: 'save_card');
                        },
                  icon: walletState.isSendingOtp
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chat_outlined, size: 18),
                  label: Text(
                    walletState.isSendingOtp
                        ? 'Enviando código...'
                        : (walletState.otpSent
                            ? 'Reenviar código por WhatsApp'
                            : 'Enviar código por WhatsApp'),
                  ),
                ),
                if (walletState.otpSent) ...[
                  const SizedBox(height: ClTokens.space4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _walletOtpCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Código WhatsApp',
                            hintText: 'Ej. 9217',
                            prefixIcon: Icon(Icons.pin_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: ClTokens.space3),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(116, 54),
                        ),
                        onPressed: walletState.isValidatingOtp
                            ? null
                            : () async {
                                final ok = await ref
                                    .read(karloPayWalletProvider.notifier)
                                    .validateOtpAndLoadCards(
                                      _walletOtpCtrl.text,
                                    );
                                if (ok && mounted) {
                                  final loaded = ref
                                          .read(karloPayCardsProvider)
                                          .valueOrNull ??
                                      const [];
                                  setState(() {
                                    if (loaded.isEmpty) {
                                      // No tiene tarjetas listadas: abrir formulario para capturar y guardar una nueva
                                      _paymentMethod = 'card_new';
                                      _saveNewCardForFuture = true;
                                    } else {
                                      // Sí tiene tarjetas guardadas: listarlas y preseleccionar su tarjeta
                                      _paymentMethod = 'card_saved';
                                      _selectedSavedCardId =
                                          _resolveActiveSavedCard(loaded)?.id;
                                    }
                                    _enrollmentError = null;
                                  });
                                }
                              },
                        child: Text(
                          walletState.isValidatingOtp
                              ? 'Validando...'
                              : 'Validar',
                        ),
                      ),
                    ],
                  ),
                ],
                if (walletState.statusMessage != null) ...[
                  const SizedBox(height: ClTokens.space3),
                  Text(
                    walletState.statusMessage!,
                    style: tt.bodySmall?.copyWith(color: cl.accent),
                  ),
                ],
                if (walletState.errorMessage != null) ...[
                  const SizedBox(height: ClTokens.space3),
                  Text(
                    walletState.errorMessage!,
                    style: tt.bodySmall?.copyWith(color: cs.error),
                  ),
                ],
              ],
            ),
          ),
        ] else if (savedCardsAsync.isLoading) ...[
          ClCard(
            padding: const EdgeInsets.all(ClTokens.space5),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(width: ClTokens.space4),
                Expanded(
                  child: Text(
                    'Consultando tus tarjetas guardadas en Karlo Pay...',
                    style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          if (hasUnlockedCards) ...[
            ClCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ...List.generate(savedCards.length, (idx) {
                    final card = savedCards[idx];
                    final isSelected =
                        !isUsingNewCard && activeSavedCard?.id == card.id;
                    return Column(
                      children: [
                        if (idx > 0)
                          Divider(color: cs.outlineVariant, height: 1),
                        _SavedCardSelectorTile(
                          card: card,
                          selected: isSelected,
                          isTop: idx == 0,
                          cvvController: _savedCardCvvCtrl,
                          amountLabel: totalStr,
                          onDelete: () async {
                            final messengerContext = context;
                            try {
                              await ref
                                  .read(karloPayCardsProvider.notifier)
                                  .deleteCard(card);
                              if (messengerContext.mounted) {
                                ToastAlerts.showSuccess(
                                  messengerContext,
                                  'Tarjeta •••• ${card.last4} eliminada de tu billetera.',
                                );
                              }
                            } catch (e) {
                              if (messengerContext.mounted) {
                                ToastAlerts.showError(
                                  messengerContext,
                                  e.toString(),
                                );
                              }
                            }
                          },
                          onSelect: () {
                            if (_selectedSavedCardId != card.id) {
                              _savedCardCvvCtrl.clear();
                            }
                            setState(() {
                              _paymentMethod = 'card_saved';
                              _selectedSavedCardId = card.id;
                              _enrollmentError = null;
                            });
                          },
                        ),
                      ],
                    );
                  }),
                  Divider(color: cs.outlineVariant, height: 1),
                  _PaymentOptionTile(
                    selected: isUsingNewCard,
                    title: 'Usar o guardar otra tarjeta',
                    subtitle: 'Paga con una tarjeta distinta de crédito o débito',
                    trailingIcon: Icons.add_card_rounded,
                    isBottom: true,
                    onTap: () => setState(() {
                      _paymentMethod = 'card_new';
                      _enrollmentError = null;
                    }),
                  ),
                ],
              ),
            ),
          ] else ...[
            ClBanner(
              title: 'No tienes tarjetas guardadas aún',
              message:
                  'Tu celular +52 ${walletState.phoneNumber} ya está verificado. Captura tu tarjeta abajo y activa la opción para guardarla en tu Phone Wallet.',
              variant: ClBannerVariant.info,
            ),
            const SizedBox(height: ClTokens.space3),
          ],
        ],

        if (isUsingNewCard) ...[
          const SizedBox(height: ClTokens.space4),
          ClCard(
            padding: const EdgeInsets.all(ClTokens.space5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'NUEVA TARJETA',
                  style: context.clType.eyebrow.copyWith(color: cl.accent),
                ),
                const SizedBox(height: ClTokens.space3),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const SizedBox(
                          width: double.infinity,
                          child: Text('Crédito', textAlign: TextAlign.center),
                        ),
                        selected: _cardType == 'credit',
                        onSelected: (_) =>
                            setState(() => _cardType = 'credit'),
                      ),
                    ),
                    const SizedBox(width: ClTokens.space3),
                    Expanded(
                      child: ChoiceChip(
                        label: const SizedBox(
                          width: double.infinity,
                          child: Text('Débito', textAlign: TextAlign.center),
                        ),
                        selected: _cardType == 'debit',
                        onSelected: (_) =>
                            setState(() => _cardType = 'debit'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ClTokens.space4),
                TextField(
                  controller: _cardNumberCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (_enrollmentError != null) {
                      setState(() => _enrollmentError = null);
                    }
                  },
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(16),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Número de tarjeta',
                    hintText: '0000 0000 0000 0000',
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    hintStyle: tt.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                    prefixIcon: const Icon(Icons.credit_card_rounded),
                  ),
                ),
                const SizedBox(height: ClTokens.space3),
                TextField(
                  controller: _cardHolderCtrl,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (_) {
                    if (_enrollmentError != null) {
                      setState(() => _enrollmentError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Nombre del titular',
                    hintText:
                        selectedMembers.firstOrNull?.cleanName.toUpperCase() ??
                            'COMO APARECE EN LA TARJETA',
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    hintStyle: tt.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: ClTokens.space3),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _expMonthCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) {
                          if (_enrollmentError != null) {
                            setState(() => _enrollmentError = null);
                          }
                        },
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Mes',
                          hintText: 'MM (12)',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 16,
                          ),
                          hintStyle: tt.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: ClTokens.space3),
                    Expanded(
                      child: TextField(
                        controller: _expYearCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) {
                          if (_enrollmentError != null) {
                            setState(() => _enrollmentError = null);
                          }
                        },
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Año',
                          hintText: 'AA (28)',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 16,
                          ),
                          hintStyle: tt.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: ClTokens.space3),
                    Expanded(
                      child: TextField(
                        controller: _cvvCtrl,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        textAlign: TextAlign.center,
                        onChanged: (_) {
                          if (_enrollmentError != null) {
                            setState(() => _enrollmentError = null);
                          }
                        },
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        decoration: InputDecoration(
                          labelText: 'CVV',
                          hintText: '123',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 16,
                          ),
                          hintStyle: tt.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ClTokens.space3),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _saveNewCardForFuture,
                  onChanged: (val) async {
                    setState(() => _saveNewCardForFuture = val);
                    if (val &&
                        !walletState.canSaveNewCard &&
                        !walletState.otpSent &&
                        !walletState.isSendingOtp) {
                      final sent = await ref
                          .read(karloPayWalletProvider.notifier)
                          .sendOtp(purpose: 'save_card');
                      if (sent && context.mounted) {
                        ToastAlerts.showSuccess(
                          context,
                          'Te enviamos un código por WhatsApp. Ingrésalo arriba en "Código WhatsApp" para autorizar el guardado de tu tarjeta.',
                        );
                      }
                    }
                  },
                  title: Text(
                    'Guardar tarjeta en mi Phone Wallet',
                    style: tt.bodyMedium?.copyWith(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    walletState.canSaveNewCard
                        ? 'Quedará asociada a tu celular +52 ${walletState.phoneNumber} en Karlo Pay.'
                        : 'Al activar esta opción, valida el código de WhatsApp arriba y captura los datos de tu tarjeta.',
                    style: tt.bodySmall?.copyWith(
                      color: walletState.canSaveNewCard
                          ? cl.accent
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// COMPONENTES VISUALES DEL ASISTENTE (Progreso, Camas/Lugares, Opciones de pago)
// =============================================================================

class _SegmentedProgressBar extends StatelessWidget {
  final int currentStep;
  final int totalSteps;

  const _SegmentedProgressBar({
    required this.currentStep,
    required this.totalSteps,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: List.generate(totalSteps, (i) {
        final active = i < currentStep;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i < totalSteps - 1 ? 6 : 0),
            height: 4,
            decoration: BoxDecoration(
              color: active
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}

class _SeatPillCell extends StatelessWidget {
  final String label;
  final bool isOccupied;
  final bool isSelected;
  final VoidCallback? onTap;
  final double width;
  final double height;

  const _SeatPillCell({
    required this.label,
    required this.isOccupied,
    required this.isSelected,
    this.onTap,
    this.width = 52,
    this.height = 68,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final Color bg = isOccupied
        ? cs.surfaceContainerHigh
        : (isSelected ? cs.primary : cs.surfaceContainerLow);
    final Color fg = isOccupied
        ? cs.onSurface.withValues(alpha: 0.35)
        : (isSelected ? cs.onPrimary : cs.onSurface);

    return Semantics(
      button: !isOccupied,
      selected: isSelected,
      label: 'Lugar $label ${isOccupied ? "ocupado" : "disponible"}',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
              border: isOccupied
                  ? null
                  : Border.all(
                      color: isSelected ? cs.primary : cs.outline,
                      width: isSelected ? 2 : 1,
                    ),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSelected) ...[
                  Icon(Icons.check_rounded, size: 14, color: fg),
                  const SizedBox(width: 2),
                ],
                Text(
                  label,
                  style: tt.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SeatLegendDot extends StatelessWidget {
  final String label;
  final Color fill;
  final Color borderColor;

  const _SeatLegendDot({
    required this.label,
    required this.fill,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: borderColor, width: 1),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _SavedCardSelectorTile extends StatelessWidget {
  final KarloPaySavedCard card;
  final bool selected;
  final bool isTop;
  final TextEditingController cvvController;
  final String amountLabel;
  final VoidCallback onSelect;
  final VoidCallback? onDelete;

  const _SavedCardSelectorTile({
    required this.card,
    required this.selected,
    required this.cvvController,
    required this.amountLabel,
    required this.onSelect,
    this.onDelete,
    this.isTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    return Container(
      decoration: selected
          ? BoxDecoration(
              borderRadius: BorderRadius.vertical(
                top: isTop
                    ? const Radius.circular(ClTokens.radiusLargeIncreased)
                    : Radius.zero,
              ),
              border: Border.all(color: cs.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.vertical(
          top: isTop
              ? const Radius.circular(ClTokens.radiusLargeIncreased)
              : Radius.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.all(ClTokens.space5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                    size: 22,
                  ),
                  const SizedBox(width: ClTokens.space3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? cs.primary.withValues(alpha: 0.14)
                          : cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(ClTokens.radiusSmall),
                      border: Border.all(
                        color: selected
                            ? cs.primary.withValues(alpha: 0.4)
                            : cs.outlineVariant,
                      ),
                    ),
                    child: Text(
                      card.shortBrandBadge,
                      style: tt.labelSmall?.copyWith(
                        color: selected ? cs.primary : cs.onSurface,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: ClTokens.space3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${card.brandLabel} •••• ${card.last4}',
                              style: tt.titleSmall?.copyWith(
                                color: cs.onSurface,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: cl.accentContainer,
                                borderRadius:
                                    BorderRadius.circular(ClTokens.radiusFull),
                              ),
                              child: Text(
                                card.cardTypeLabel,
                                style: tt.labelSmall?.copyWith(
                                  color: cl.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            if (card.isDefault)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: cl.successContainer,
                                  borderRadius: BorderRadius.circular(
                                    ClTokens.radiusFull,
                                  ),
                                ),
                                child: Text(
                                  'Principal',
                                  style: tt.labelSmall?.copyWith(
                                    color: cl.onSuccessContainer,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Guardada en tu cuenta · ${card.cardHolder}',
                          style: tt.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (onDelete != null)
                    IconButton(
                      onPressed: onDelete,
                      tooltip: 'Eliminar tarjeta guardada',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              if (selected) ...[
                const SizedBox(height: ClTokens.space4),
                Container(
                  padding: const EdgeInsets.all(ClTokens.space4),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 20,
                        color: cl.accent,
                      ),
                      const SizedBox(width: ClTokens.space3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Confirma tu CVV',
                              style: tt.labelLarge?.copyWith(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Ingresa los ${card.expectedCvvLength} dígitos de seguridad para pagar $amountLabel.',
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ClTokens.space3),
                      SizedBox(
                        width: 96,
                        child: TextField(
                          controller: cvvController,
                          keyboardType: TextInputType.number,
                          obscureText: true,
                          textAlign: TextAlign.center,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(3),
                          ],
                          decoration: InputDecoration(
                            labelText: 'CVV',
                            hintText: '123',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 14,
                            ),
                            hintStyle: tt.bodyMedium?.copyWith(
                              color: cs.onSurfaceVariant.withValues(alpha: 0.55),
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final IconData trailingIcon;
  final VoidCallback onTap;
  final bool isTop;
  final bool isBottom;

  const _PaymentOptionTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.trailingIcon,
    required this.onTap,
    this.isTop = false,
    this.isBottom = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Container(
      decoration: selected
          ? BoxDecoration(
              borderRadius: BorderRadius.vertical(
                top: isTop
                    ? const Radius.circular(ClTokens.radiusLargeIncreased)
                    : Radius.zero,
                bottom: isBottom
                    ? const Radius.circular(ClTokens.radiusLargeIncreased)
                    : Radius.zero,
              ),
              border: Border.all(color: cs.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
        child: Padding(
          padding: const EdgeInsets.all(ClTokens.space5),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? cs.primary : cs.onSurfaceVariant,
                size: 22,
              ),
              const SizedBox(width: ClTokens.space4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: tt.titleSmall?.copyWith(color: cs.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: tt.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ClTokens.space3),
              Icon(trailingIcon, color: cs.onSurfaceVariant, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3.12 CAMA / LUGAR APARTADO · PAGA EN CAJA O KIOSCO
// =============================================================================

class _HeldSpotKioskScreen extends ConsumerStatefulWidget {
  final int? inscripcionId;
  final List<int> inscripcionIds;
  final String? checkoutToken;
  final String seatWord;
  final String? seatNumber;
  final String lineaCaptura;
  final String memberNumber;
  final double amount;
  final String activityName;
  final String? bannerUrl;
  final String? scheduleDaysNatural;
  final String? startTime;
  final String location;
  final String? firstClassLabel;
  final String beneficiaryName;
  final List<String> beneficiariesList;
  final bool isSelfOnly;

  const _HeldSpotKioskScreen({
    this.inscripcionId,
    this.inscripcionIds = const [],
    this.checkoutToken,
    required this.seatWord,
    this.seatNumber,
    required this.lineaCaptura,
    required this.memberNumber,
    required this.amount,
    required this.activityName,
    this.bannerUrl,
    this.scheduleDaysNatural,
    this.startTime,
    required this.location,
    this.firstClassLabel,
    required this.beneficiaryName,
    this.beneficiariesList = const [],
    required this.isSelfOnly,
  });

  @override
  ConsumerState<_HeldSpotKioskScreen> createState() =>
      _HeldSpotKioskScreenState();
}

class _HeldSpotKioskScreenState extends ConsumerState<_HeldSpotKioskScreen> {
  bool _isReleasing = false;

  Future<void> _openPayNowSheet(String amountStr) async {
    final token = widget.checkoutToken;
    if (token == null || token.isEmpty) return;

    final savedCards =
        ref.read(karloPayCardsProvider).valueOrNull ?? const <KarloPaySavedCard>[];
    String? selectedCardId = savedCards.isNotEmpty
        ? (savedCards.where((c) => c.isDefault).firstOrNull?.id ??
            savedCards.first.id)
        : null;
    bool useNewCard = savedCards.isEmpty;
    bool saveCardForFuture = true;

    final savedCvvCtrl = TextEditingController();
    final cardCtrl = TextEditingController();
    final holderCtrl =
        TextEditingController(text: widget.beneficiaryName.toUpperCase());
    final mmCtrl = TextEditingController();
    final yyCtrl = TextEditingController();
    final cvvCtrl = TextEditingController();
    String cardType = 'credit';
    bool charging = false;
    String? errMsg;
    String? paidCardSummary;
    String? authorizationCode;

    final paid = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;
            final tt = Theme.of(ctx).textTheme;
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final activeSaved = selectedCardId != null
                ? savedCards.where((c) => c.id == selectedCardId).firstOrNull
                : null;

            return ClSwipeDownDismissible(
              child: Container(
              padding: EdgeInsets.fromLTRB(
                ClTokens.space6,
                ClTokens.space4,
                ClTokens.space6,
                ClTokens.space7 + bottomInset,
              ),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(ClTokens.radiusExtraLarge),
                ),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Pagar con Karlo Pay · $amountStr',
                        style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: ClTokens.space4),
                      if (errMsg != null) ...[
                        ClBanner(
                          title: 'Error de cobro',
                          message: errMsg!,
                          variant: ClBannerVariant.error,
                        ),
                        const SizedBox(height: ClTokens.space3),
                      ],
                      if (savedCards.isNotEmpty) ...[
                        ...savedCards.map((c) {
                          final isSel = !useNewCard && selectedCardId == c.id;
                          return Padding(
                            padding:
                                const EdgeInsets.only(bottom: ClTokens.space2),
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(ClTokens.radiusMedium),
                              onTap: () => setSheetState(() {
                                if (selectedCardId != c.id) {
                                  savedCvvCtrl.clear();
                                }
                                useNewCard = false;
                                selectedCardId = c.id;
                                errMsg = null;
                              }),
                              child: Container(
                                padding: const EdgeInsets.all(ClTokens.space3),
                                decoration: BoxDecoration(
                                  color: cs.surface,
                                  borderRadius: BorderRadius.circular(
                                    ClTokens.radiusMedium,
                                  ),
                                  border: Border.all(
                                    color:
                                        isSel ? cs.primary : cs.outlineVariant,
                                    width: isSel ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          isSel
                                              ? Icons
                                                  .radio_button_checked_rounded
                                              : Icons
                                                  .radio_button_unchecked_rounded,
                                          color: isSel
                                              ? cs.primary
                                              : cs.onSurfaceVariant,
                                          size: 20,
                                        ),
                                        const SizedBox(width: ClTokens.space3),
                                        Expanded(
                                          child: Text(
                                            '${c.maskedSummary} · ${c.cardTypeLabel} (${c.expiryLabel})',
                                            style: tt.bodyMedium?.copyWith(
                                              color: cs.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isSel) ...[
                                      const SizedBox(height: ClTokens.space3),
                                      TextField(
                                        controller: savedCvvCtrl,
                                        keyboardType: TextInputType.number,
                                        obscureText: true,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(
                                            c.expectedCvvLength,
                                          ),
                                        ],
                                        decoration: InputDecoration(
                                          labelText:
                                              'CVV (${c.expectedCvvLength} dígitos)',
                                          hintText: '123',
                                          isDense: true,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        TextButton.icon(
                          onPressed: () => setSheetState(() {
                            useNewCard = !useNewCard;
                            errMsg = null;
                          }),
                          icon: Icon(
                            useNewCard
                                ? Icons.credit_card_rounded
                                : Icons.add_card_rounded,
                            size: 18,
                          ),
                          label: Text(
                            useNewCard
                                ? 'Elegir una tarjeta guardada'
                                : 'Usar otra tarjeta',
                          ),
                        ),
                        const SizedBox(height: ClTokens.space2),
                      ],
                      if (useNewCard) ...[
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const SizedBox(
                                  width: double.infinity,
                                  child: Text(
                                    'Crédito',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                selected: cardType == 'credit',
                                onSelected: (_) =>
                                    setSheetState(() => cardType = 'credit'),
                              ),
                            ),
                            const SizedBox(width: ClTokens.space3),
                            Expanded(
                              child: ChoiceChip(
                                label: const SizedBox(
                                  width: double.infinity,
                                  child: Text(
                                    'Débito',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                selected: cardType == 'debit',
                                onSelected: (_) =>
                                    setSheetState(() => cardType = 'debit'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: ClTokens.space3),
                        TextField(
                          controller: cardCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(16),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Número de tarjeta',
                            hintText: '0000 0000 0000 0000',
                          ),
                        ),
                        const SizedBox(height: ClTokens.space3),
                        TextField(
                          controller: holderCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Nombre del titular',
                          ),
                        ),
                        const SizedBox(height: ClTokens.space3),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: mmCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(2),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Mes',
                                  hintText: 'MM',
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 16,
                                  ),
                                  hintStyle: tt.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: ClTokens.space3),
                            Expanded(
                              child: TextField(
                                controller: yyCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(2),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Año',
                                  hintText: 'AA',
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 16,
                                  ),
                                  hintStyle: tt.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: ClTokens.space3),
                            Expanded(
                              child: TextField(
                                controller: cvvCtrl,
                                keyboardType: TextInputType.number,
                                obscureText: true,
                                textAlign: TextAlign.center,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(3),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'CVV',
                                  hintText: '123',
                                  floatingLabelBehavior:
                                      FloatingLabelBehavior.always,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 16,
                                  ),
                                  hintStyle: tt.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: ClTokens.space2),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: saveCardForFuture,
                          onChanged: (v) =>
                              setSheetState(() => saveCardForFuture = v),
                          title: Text(
                            'Guardar tarjeta para próximos pagos',
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: ClTokens.space5),
                      SizedBox(
                        height: ClTokens.buttonHeight,
                        child: FilledButton(
                          onPressed: charging
                              ? null
                              : () async {
                                  setSheetState(() {
                                    charging = true;
                                    errMsg = null;
                                  });
                                  try {
                                    Map<String, dynamic> res;
                                    final sheetWallet =
                                        ref.read(karloPayWalletProvider);
                                    if (!useNewCard && activeSaved != null) {
                                      final cleanCvv = savedCvvCtrl.text
                                          .replaceAll(RegExp(r'\D'), '');
                                      if (cleanCvv.length <
                                          activeSaved.expectedCvvLength) {
                                        throw Exception(
                                          'Ingresa el CVV de tu tarjeta ${activeSaved.maskedSummary}.',
                                        );
                                      }
                                      try {
                                        res = await ref
                                            .read(karloPaySdkServiceProvider)
                                            .chargeSavedCardAndReconcile(
                                              checkoutToken: token,
                                              savedCardId:
                                                  activeSaved.numericId,
                                              methodPayment:
                                                  activeSaved.methodPayment,
                                              formatPayment:
                                                  activeSaved.formatPayment,
                                              bankFees: activeSaved.bankFees,
                                              cardHolder:
                                                  activeSaved.cardHolder,
                                              securityCode: cleanCvv,
                                            );
                                      } finally {
                                        savedCvvCtrl.clear();
                                      }
                                      paidCardSummary =
                                          activeSaved.maskedSummary;
                                    } else {
                                      final cleanDigits = cardCtrl.text
                                          .replaceAll(RegExp(r'\D'), '');
                                      final holder = holderCtrl.text
                                          .trim()
                                          .toUpperCase();
                                      final mm = mmCtrl.text
                                          .trim()
                                          .padLeft(2, '0');
                                      final rawY = yyCtrl.text.trim();
                                      final yyyy = rawY.length == 2
                                          ? '20$rawY'
                                          : rawY;
                                      final cleanCvv = cvvCtrl.text.trim();
                                      if (cleanDigits.length < 15) {
                                        throw Exception(
                                          'Ingresa los 15 o 16 dígitos de tu tarjeta.',
                                        );
                                      }
                                      if (rawY.length != 2 ||
                                          !KarloPaySavedCard.isExpiryValid(
                                              mm, rawY)) {
                                        throw Exception(
                                          'Ingresa una fecha de vencimiento vigente (MM y AA).',
                                        );
                                      }
                                      if (cleanCvv.length < 3) {
                                        throw Exception(
                                          'Ingresa el código de seguridad (CVV).',
                                        );
                                      }

                                      if (saveCardForFuture &&
                                          sheetWallet.canSaveNewCard) {
                                        await ref
                                            .read(
                                                karloPayCardsProvider.notifier)
                                            .saveNewCard(
                                              cardNumberDigits: cleanDigits,
                                              cardHolder: holder,
                                              expMonth: mm,
                                              expYearTwoDigits: rawY,
                                              securityCode: cleanCvv,
                                            );
                                      }

                                      try {
                                        res = await ref
                                            .read(activitiesProvider.notifier)
                                            .procesarPagoKarloPay(
                                              checkoutToken: token,
                                              cardNumber: cleanDigits,
                                              cardHolder: holder,
                                              expirationMonth: mm,
                                              expirationYear: yyyy,
                                              securityCode: cleanCvv,
                                              methodPayment: cardType,
                                            );
                                      } finally {
                                        cvvCtrl.clear();
                                      }
                                      final brand =
                                          KarloPaySavedCard.detectBrand(
                                        cleanDigits,
                                      );
                                      final last4 = cleanDigits.substring(
                                        cleanDigits.length - 4,
                                      );
                                      final brandName = switch (brand) {
                                        'mastercard' => 'Mastercard',
                                        'visa' => 'Visa',
                                        'amex' => 'American Express',
                                        _ => 'Tarjeta',
                                      };
                                      paidCardSummary = '$brandName •••• $last4';
                                    }
                                    authorizationCode = res['authorization_code']
                                        ?.toString()
                                        .trim();
                                    if (ctx.mounted) Navigator.of(ctx).pop(true);
                                  } catch (e) {
                                    setSheetState(() {
                                      charging = false;
                                      errMsg = e
                                          .toString()
                                          .replaceFirst('Exception: ', '');
                                    });
                                  }
                                },
                          child: Text(
                            charging ? 'Procesando...' : 'Pagar $amountStr',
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

    if (paid == true && mounted) {
      final benefs = widget.beneficiariesList.isNotEmpty
          ? widget.beneficiariesList
          : [widget.beneficiaryName];
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => _EnrollmentSuccessScreen(
            activityName: widget.activityName,
            bannerUrl: widget.bannerUrl,
            scheduleDaysNatural: widget.scheduleDaysNatural,
            startTime: widget.startTime,
            location: widget.location,
            firstClassLabel: widget.firstClassLabel,
            beneficiaries: benefs,
            isSelfOnly: widget.isSelfOnly,
            selectedLugar: widget.seatNumber != null
                ? '${widget.seatWord} ${widget.seatNumber}'
                : null,
            paidAmount: widget.amount,
            paidCardSummary: paidCardSummary,
            authorizationCode: authorizationCode,
          ),
        ),
      );
    }
  }

  Future<void> _releaseSpot() async {
    final confirmed = await showClConfirmBottomSheet(
      context: context,
      title: '¿Soltar ${widget.seatWord}?',
      description:
          'El apartado quedará libre de inmediato para otros socios.',
      safeButtonLabel: 'Mantener apartado',
      destructiveButtonLabel: 'Sí, soltar ${widget.seatWord}',
    );
    if (confirmed != true || !mounted) return;

    final ids = widget.inscripcionIds.isNotEmpty
        ? widget.inscripcionIds
        : (widget.inscripcionId != null ? [widget.inscripcionId!] : const <int>[]);
    if (ids.isNotEmpty) {
      setState(() => _isReleasing = true);
      try {
        final apiClient = ref.read(apiClientNotifierProvider);
        await apiClient.dio.post(
          'arzsuite/actividades/cancelar-inscripcion',
          data: {
            'inscripcion_id': ids.first,
            'inscripcion_ids': ids,
          },
        );
        ref.invalidate(familyAgendaProvider);
        ref.invalidate(activitiesProvider);
      } catch (_) {}
    }
    if (mounted) {
      ToastAlerts.showSuccess(context, 'Apartado liberado');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    final deadline = DateTime.now().add(const Duration(hours: 2));
    final deadlineStr =
        '${deadline.hour.toString().padLeft(2, '0')}:${deadline.minute.toString().padLeft(2, '0')}';
    final capSeat =
        '${widget.seatWord[0].toUpperCase()}${widget.seatWord.substring(1)}';
    final amountStr = '\$${widget.amount.toStringAsFixed(0)}';

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ClDetailTopBar(
            title: '$capSeat apartada',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              ClTokens.marginCompact,
              ClTokens.space4,
              ClTokens.marginCompact,
              ClTokens.space8,
            ),
            child: ResponsiveContainer(
              padding: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Tarjeta de hora límite en cifras tabulares grandes (Hood 3.12)
                  ClCard(
                    padding: const EdgeInsets.all(ClTokens.space6),
                    child: Column(
                      children: [
                        Text(
                          'PAGA ANTES DE LAS',
                          style:
                              context.clType.eyebrow.copyWith(color: cl.accent),
                        ),
                        const SizedBox(height: ClTokens.space2),
                        Text(
                          deadlineStr,
                          style: tt.displaySmall?.copyWith(
                            color: cs.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: ClTokens.space3),
                        Text(
                          'Tienes 2 horas para completar el pago. Si vence el plazo, tu ${widget.seatWord} se libera automáticamente.',
                          textAlign: TextAlign.center,
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ClTokens.space4),

                  // QR para kiosco de autoservicio
                  ClCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(ClTokens.radiusMedium),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: QrImageView(
                            data: 'PAY:${widget.lineaCaptura}',
                            size: 76,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                        const SizedBox(width: ClTokens.space4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'En kiosco',
                                style: tt.titleSmall
                                    ?.copyWith(color: cs.onSurface),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Escanea este código en cualquier kiosco de autoservicio del club.',
                                style: tt.bodySmall
                                    ?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ClTokens.space4),

                  // Referencia en caja / recepción
                  ClCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'En caja',
                          style: tt.titleSmall?.copyWith(color: cs.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Da tu número de socio, ${widget.memberNumber}, y la referencia ${widget.lineaCaptura}.',
                          style: tt.bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: ClTokens.space7),
                  if (widget.checkoutToken != null &&
                      widget.checkoutToken!.isNotEmpty) ...[
                    SizedBox(
                      height: ClTokens.buttonHeight,
                      child: FilledButton(
                        onPressed: () => _openPayNowSheet(amountStr),
                        child: Text('Pagar ahora en la app · $amountStr'),
                      ),
                    ),
                    const SizedBox(height: ClTokens.space3),
                  ],
                  SizedBox(
                    height: ClTokens.buttonHeight,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const MisClasesScreen(),
                          ),
                        );
                      },
                      child: const Text('Ver mis clases'),
                    ),
                  ),
                  const SizedBox(height: ClTokens.space3),
                  Center(
                    child: TextButton(
                      onPressed: _isReleasing ? null : _releaseSpot,
                      child: Text(
                        _isReleasing
                            ? 'Liberando...'
                            : 'Soltar la ${widget.seatWord}',
                        style: tt.labelLarge?.copyWith(color: cs.error),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 3.14 SOLICITUD DE PAGO AL TITULAR
// =============================================================================

class _PaymentRequestPreviewScreen extends StatelessWidget {
  final String requesterName;
  final String titularName;
  final String activityName;
  final String? seatLabel;
  final String whenLabel;
  final String costLabel;
  final String amountFormatted;

  const _PaymentRequestPreviewScreen({
    required this.requesterName,
    required this.titularName,
    required this.activityName,
    this.seatLabel,
    required this.whenLabel,
    required this.costLabel,
    required this.amountFormatted,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final initials = requesterName
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final deadline = DateTime.now().add(const Duration(hours: 2));
    final deadlineStr =
        '${deadline.hour.toString().padLeft(2, '0')}:${deadline.minute.toString().padLeft(2, '0')}';

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const ClDetailTopBar(title: 'Solicitud de pago'),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              ClTokens.marginCompact,
              ClTokens.space4,
              ClTokens.marginCompact,
              ClTokens.space8,
            ),
            child: ResponsiveContainer(
              padding: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials.isEmpty ? 'CL' : initials,
                          style: tt.titleSmall?.copyWith(color: cl.accent),
                        ),
                      ),
                      const SizedBox(width: ClTokens.space4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Enviada a $titularName',
                              style: tt.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                            Text(
                              'Quiere asistir a ${activityName.toLowerCase()}',
                              style: tt.headlineSmall
                                  ?.copyWith(color: cs.onSurface),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: ClTokens.space5),
                  ClCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ClListItem(
                          icon: Icons.directions_run_rounded,
                          overline: 'Actividad',
                          title: seatLabel != null
                              ? '$activityName · $seatLabel'
                              : activityName,
                        ),
                        Divider(color: cs.outlineVariant, height: 1),
                        ClListItem(
                          icon: Icons.calendar_today_outlined,
                          overline: 'Cuándo',
                          title: whenLabel,
                        ),
                        Divider(color: cs.outlineVariant, height: 1),
                        ClListItem(
                          icon: Icons.payments_outlined,
                          overline: 'Costo',
                          title: costLabel,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ClTokens.space4),
                  ClBanner(
                    title: 'Tu lugar se guarda hasta las $deadlineStr',
                    message:
                        'Avisamos a $titularName para autorizar el pago de $amountFormatted desde su app.',
                    variant: ClBannerVariant.warning,
                    icon: Icons.schedule_rounded,
                  ),
                  const SizedBox(height: ClTokens.space7),
                  SizedBox(
                    height: ClTokens.buttonHeight,
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => const MisClasesScreen(),
                          ),
                        );
                      },
                      child: const Text('Ver mis clases'),
                    ),
                  ),
                  const SizedBox(height: ClTokens.space3),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Volver a actividades',
                        style: tt.labelLarge?.copyWith(color: cl.accent),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 3.6 INSCRIPCIÓN LISTA / 3.11 PAGO LISTO
// =============================================================================

class _EnrollmentSuccessScreen extends StatelessWidget {
  final String activityName;
  final String? bannerUrl;
  final String? scheduleDaysNatural;
  final String? startTime;
  final String location;
  final String? firstClassLabel;
  final List<String> beneficiaries;
  final bool isSelfOnly;
  final String? selectedLugar;
  final double? paidAmount;
  final String? paidCardSummary;
  final String? authorizationCode;

  const _EnrollmentSuccessScreen({
    required this.activityName,
    this.bannerUrl,
    this.scheduleDaysNatural,
    this.startTime,
    required this.location,
    this.firstClassLabel,
    required this.beneficiaries,
    required this.isSelfOnly,
    this.selectedLugar,
    this.paidAmount,
    this.paidCardSummary,
    this.authorizationCode,
  });

  String _buildHeadline() {
    if (selectedLugar != null && selectedLugar!.trim().isNotEmpty) {
      final word = selectedLugar!.split(' ').first;
      return 'Tu $word te espera';
    }
    if (beneficiaries.length > 1) {
      return 'Quedaron inscritos';
    }
    if (!isSelfOnly && beneficiaries.isNotEmpty) {
      final first = beneficiaries.first.split(' ').first;
      return '$first ya tiene lugar';
    }
    return 'Quedaste inscrito';
  }

  String _buildHeroSubtitle() {
    final parts = <String>[activityName];
    if (scheduleDaysNatural != null && startTime != null) {
      parts.add('${scheduleDaysNatural!} a las $startTime');
    } else if (scheduleDaysNatural != null) {
      parts.add(scheduleDaysNatural!);
    } else if (startTime != null) {
      parts.add('a las $startTime');
    }
    String line = parts.join(' · ');
    if (selectedLugar != null && selectedLugar!.trim().isNotEmpty) {
      line = '$line · $selectedLugar';
    } else if (location.trim().isNotEmpty) {
      line = '$line en $location';
    }
    return line;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ResponsiveContainer(
              padding: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClHeroCover(
                    height: ClTokens.heroHeight,
                    image: clCachedImageProvider(bannerUrl, cacheWidth: 900),
                    topBadge: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: cl.successContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: cl.onSuccessContainer,
                        size: 22,
                      ),
                    ),
                    title: _buildHeadline(),
                    subtitle: _buildHeroSubtitle(),
                  ),
                  Transform.translate(
                    offset: const Offset(0, -ClTokens.heroOverlapNext),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ClTokens.marginCompact,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ClCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                if (paidAmount != null && paidAmount! > 0) ...[
                                  ClListItem(
                                    icon: Icons.receipt_long_outlined,
                                    overline: 'Pago confirmado · Karlo Pay',
                                    title:
                                        'Pagaste \$${paidAmount!.toStringAsFixed(0)} en la app',
                                    subtitle: [
                                      if (paidCardSummary != null &&
                                          paidCardSummary!.trim().isNotEmpty)
                                        paidCardSummary!,
                                      if (authorizationCode != null &&
                                          authorizationCode!.trim().isNotEmpty)
                                        'Aut. $authorizationCode',
                                      'El recibo queda en Perfil · Saldos y pagos',
                                    ].join(' · '),
                                  ),
                                  Divider(color: cs.outlineVariant, height: 1),
                                ],
                                ClListItem(
                                  icon: Icons.event_available_rounded,
                                  overline: 'Tu primera clase',
                                  title: firstClassLabel ??
                                      (startTime != null
                                          ? 'Próxima sesión · $startTime'
                                          : activityName),
                                ),
                                if (!isSelfOnly && beneficiaries.isNotEmpty) ...[
                                  Divider(color: cs.outlineVariant, height: 1),
                                  ClListItem(
                                    icon: Icons.person_outline_rounded,
                                    overline: 'Para',
                                    title: beneficiaries.join(', '),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: ClTokens.space7),
                          SizedBox(
                            height: ClTokens.buttonHeight,
                            child: FilledButton(
                              onPressed: () {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => const MisClasesScreen(),
                                  ),
                                );
                              },
                              child: const Text('Ver mis clases'),
                            ),
                          ),
                          const SizedBox(height: ClTokens.space3),
                          SizedBox(
                            height: ClTokens.minTouchTarget,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              style: TextButton.styleFrom(
                                foregroundColor: cl.accent,
                              ),
                              child: Text(
                                'Volver a actividades',
                                style: tt.labelLarge?.copyWith(
                                  color: cl.accent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: ClTokens.space8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
