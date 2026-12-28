import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/utils/cl_formatters.dart';
import 'package:app_arzsuite/core/widgets/cl_backdrop.dart';
import 'package:app_arzsuite/core/widgets/cl_components.dart';
import 'package:app_arzsuite/core/widgets/responsive_container.dart';
import 'package:app_arzsuite/core/widgets/toast_alerts.dart';
import 'package:app_arzsuite/features/activities/models/activity_model.dart';
import 'package:app_arzsuite/features/activities/models/family_agenda_item.dart';
import 'package:app_arzsuite/features/activities/providers/activities_provider.dart';
import 'package:app_arzsuite/features/activities/providers/family_agenda_provider.dart';

/// Pantalla para cambiar el día, la hora y/o el lugar (cama/bici/cancha) de una
/// sesión reservada dentro de la vigencia de su plan (`fechaFinPlan`), sin cobro extra.
class ActivityRescheduleSessionView extends ConsumerStatefulWidget {
  final FamilyAgendaItem item;

  const ActivityRescheduleSessionView({
    super.key,
    required this.item,
  });

  @override
  ConsumerState<ActivityRescheduleSessionView> createState() =>
      _ActivityRescheduleSessionViewState();
}

class _RescheduleOption {
  final String key;
  final ActivityGroupModel grupo;
  final ActivityTeamModel equipo;
  final ActivityScheduleModel horario;
  final ActivityAreaPlanoModel? effectivePlano;
  final int effectiveCupoMaximo;
  final String title;
  final String startHm;
  final String subtitle;
  final String? professorName;
  final int? spotsAvailable;
  final bool tieneCupo;
  final bool isFull;
  final bool isPast;
  final String? sameClubConflictLabel;
  final List<String> occupiedSeats;

  bool get hasConflict =>
      sameClubConflictLabel != null && sameClubConflictLabel!.isNotEmpty;

  bool get isSelectable => !isFull && !isPast && !hasConflict;

  const _RescheduleOption({
    required this.key,
    required this.grupo,
    required this.equipo,
    required this.horario,
    required this.effectivePlano,
    required this.effectiveCupoMaximo,
    required this.title,
    required this.startHm,
    required this.subtitle,
    this.professorName,
    required this.spotsAvailable,
    required this.tieneCupo,
    required this.isFull,
    required this.isPast,
    this.sameClubConflictLabel,
    required this.occupiedSeats,
  });
}

class _ActivityRescheduleSessionViewState
    extends ConsumerState<ActivityRescheduleSessionView> {
  DateTime? _selectedDate;
  String? _selectedScheduleKey;
  String? _selectedProfessorFilter;
  String? _selectedLugar;
  bool _initialized = false;
  bool _isSaving = false;
  final ValueNotifier<double> _dayPageProgress = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _dayPageProgress.dispose();
    super.dispose();
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _nowHm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _seatNoun(ActivityModel a) {
    final lower = a.nombre.toLowerCase();
    if (lower.contains('pilates')) return 'cama';
    if (lower.contains('spinning') || lower.contains('bikla')) return 'bici';
    if (lower.contains('tenis') ||
        lower.contains('pádel') ||
        lower.contains('padel')) {
      return 'cancha';
    }
    return 'lugar';
  }

  List<DateTime> _computeAllowedDays(ActivityModel activity) {
    final weekdays = <int>{};
    for (final g in activity.grupos) {
      for (final eq in g.equipos) {
        for (final h in eq.horarios) {
          if (h.diaSemana >= 1 && h.diaSemana <= 7) {
            weekdays.add(h.diaSemana);
          }
        }
      }
    }
    if (weekdays.isEmpty) return [];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime maxDate = today.add(const Duration(days: 30));
    if (widget.item.fechaFinPlan != null &&
        widget.item.fechaFinPlan!.length >= 10) {
      final parsedEnd =
          DateTime.tryParse(widget.item.fechaFinPlan!.substring(0, 10));
      if (parsedEnd != null) {
        maxDate = DateTime(parsedEnd.year, parsedEnd.month, parsedEnd.day);
      }
    }
    if (maxDate.isBefore(today)) {
      maxDate = today.add(const Duration(days: 14));
    }

    final totalSpan = maxDate.difference(today).inDays.clamp(0, 366);
    final days = <DateTime>[];
    for (int i = 0; i <= totalSpan; i++) {
      final d = today.add(Duration(days: i));
      if (weekdays.contains(d.weekday)) {
        days.add(d);
      }
    }
    return days;
  }

  List<String> _occupiedSeatsForDate(
    ActivityScheduleModel h,
    DateTime targetDate,
  ) {
    final targetKey = _ymd(targetDate);
    final isSameOriginalSlot =
        widget.item.horarioId == h.id && widget.item.fechaSesion == targetKey;
    final myCurrentSeat = widget.item.lugarSeleccionado?.trim();

    final occupied = <String>{};
    h.lugaresPorFecha.forEach((key, seats) {
      bool matches = false;
      if (key == targetKey || key == 'permanente') {
        matches = true;
      } else if (key.contains('..')) {
        final parts = key.split('..');
        if (parts.length == 2) {
          final start = parts[0] == 'inicio' ? '0000-01-01' : parts[0];
          final end = parts[1];
          if (targetKey.compareTo(start) >= 0 &&
              targetKey.compareTo(end) <= 0) {
            matches = true;
          }
        }
      }
      if (matches) {
        for (final s in seats) {
          if (isSameOriginalSlot &&
              myCurrentSeat != null &&
              s.toLowerCase() == myCurrentSeat.toLowerCase()) {
            // Permitir conservar o cambiar su propio lugar actual en esa misma sesión
            continue;
          }
          occupied.add(s);
        }
      }
    });
    return occupied.toList();
  }

  ActivityAreaPlanoModel? _resolveEffectivePlano(
    ActivityModel activity,
    ActivityGroupModel grupo,
    ActivityScheduleModel h,
  ) {
    if (h.plano != null && h.plano!.posiciones.isNotEmpty) {
      return h.plano;
    }
    for (final eq in grupo.equipos) {
      for (final sib in eq.horarios) {
        if (sib.plano != null && sib.plano!.posiciones.isNotEmpty) {
          return sib.plano;
        }
      }
    }
    ActivityAreaPlanoModel? singleActPlano;
    int? singleActAreaId;
    bool multipleDistinctPlans = false;
    for (final g in activity.grupos) {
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

  String? _resolveFallbackPlaceLabel(
    ActivityModel activity,
    ActivityGroupModel grupo,
  ) {
    for (final eq in grupo.equipos) {
      for (final sib in eq.horarios) {
        final area = sib.areaName?.trim();
        if (area != null && area.isNotEmpty) return area;
        final lug = sib.lugar?.trim();
        if (lug != null && lug.isNotEmpty) return lug;
      }
    }
    final distinctPlaces = <String>{};
    for (final g in activity.grupos) {
      for (final eq in g.equipos) {
        for (final sib in eq.horarios) {
          final area = sib.areaName?.trim();
          if (area != null && area.isNotEmpty) {
            distinctPlaces.add(area);
          } else {
            final lug = sib.lugar?.trim();
            if (lug != null && lug.isNotEmpty) distinctPlaces.add(lug);
          }
        }
      }
    }
    return distinctPlaces.length == 1 ? distinctPlaces.first : null;
  }

  List<String> _validSeatLabelsForOption(_RescheduleOption opt) {
    final plano = opt.effectivePlano;
    if (plano != null && plano.posiciones.isNotEmpty) {
      return plano.posiciones
          .where((p) =>
              p.isActive &&
              p.tipo != 'vacio' &&
              p.tipo != 'instructor' &&
              p.etiqueta.trim().isNotEmpty)
          .map((p) => p.etiqueta.trim())
          .toList();
    }
    final count = opt.effectiveCupoMaximo.clamp(1, 30);
    return List<String>.generate(count, (i) => '${i + 1}');
  }

  String? _matchValidAvailableSeat(_RescheduleOption opt, String? candidate) {
    final clean = candidate?.trim();
    if (clean == null || clean.isEmpty) return null;
    if (opt.occupiedSeats
        .any((s) => s.toLowerCase() == clean.toLowerCase())) {
      return null;
    }
    final validLabels = _validSeatLabelsForOption(opt);
    for (final label in validLabels) {
      if (label.toLowerCase() == clean.toLowerCase()) {
        return label;
      }
    }
    return null;
  }

  static (String, String)? _parseTimeRangeHm(String? rangeStr) {
    if (rangeStr == null || rangeStr.isEmpty) return null;
    final match =
        RegExp(r'(\d{2}:\d{2}).*?(\d{2}:\d{2})').firstMatch(rangeStr);
    if (match == null) return null;
    return (match.group(1)!, match.group(2)!);
  }

  /// Detecta si el integrante de esta sesión ya tiene otra clase inscrita en el MISMO club
  /// que se empalme en fecha y hora (si la otra clase es en otro club diferente, NO se bloquea).
  String? _findAgendaOverlapInSameClub({
    required ActivityModel activity,
    required DateTime targetDate,
    required String startHm,
    required String endHm,
    required List<FamilyAgendaItem> agendaItems,
  }) {
    final targetDateStr = _ymd(targetDate);
    for (final ag in agendaItems) {
      if (ag.isMatch || ag.tipo != 'clase') continue;
      if (ag.id == widget.item.id &&
          (ag.fechaSesion == null || ag.fechaSesion == widget.item.fechaSesion)) {
        continue;
      }
      if (widget.item.socioId.isNotEmpty &&
          ag.socioId.isNotEmpty &&
          ag.socioId != widget.item.socioId) {
        continue;
      }
      if (ag.clubId != null && ag.clubId != activity.clubId) {
        continue;
      }
      final agDate = ag.fechaSesion != null && ag.fechaSesion!.length >= 10
          ? ag.fechaSesion!.substring(0, 10)
          : _ymd(DateTime.fromMillisecondsSinceEpoch(ag.timestamp * 1000));
      if (agDate != targetDateStr) continue;

      final parsed = _parseTimeRangeHm(ag.timeRange);
      if (parsed == null) continue;
      final (exStart, exEnd) = parsed;
      if (startHm.compareTo(exEnd) < 0 && endHm.compareTo(exStart) > 0) {
        final cleanTitle =
            ClFormatters.activityName(ag.title.split('·').first.trim());
        return 'Empalma con $cleanTitle ($exStart a $exEnd)';
      }
    }
    return null;
  }

  List<_RescheduleOption> _buildDayOptions(
    ActivityModel activity,
    DateTime selectedDate, [
    List<FamilyAgendaItem> agendaItems = const [],
  ]) {
    final now = DateTime.now();
    final isToday = _sameDay(selectedDate, now);
    final nowHm = _nowHm(now);
    final result = <_RescheduleOption>[];

    for (final grupo in activity.grupos) {
      final fallbackPlace = _resolveFallbackPlaceLabel(activity, grupo);
      for (final eq in grupo.equipos) {
        for (final h in eq.horarios) {
          if (h.diaSemana != selectedDate.weekday) continue;
          final start = h.horaInicio.length >= 5
              ? h.horaInicio.substring(0, 5)
              : h.horaInicio;
          final end =
              h.horaFin.length >= 5 ? h.horaFin.substring(0, 5) : h.horaFin;

          final profClean = h.profesorName?.trim().isNotEmpty == true
              ? ClFormatters.professorName(h.profesorName)
              : null;
          final effectiveProf =
              (profClean != null && profClean != 'Por asignar')
                  ? profClean
                  : null;
          final placeClean = h.areaName?.trim().isNotEmpty == true
              ? h.areaName!.trim()
              : (h.lugar?.trim().isNotEmpty == true
                  ? h.lugar!.trim()
                  : fallbackPlace);

          final conflictMsg = _findAgendaOverlapInSameClub(
            activity: activity,
            targetDate: selectedDate,
            startHm: start,
            endHm: end,
            agendaItems: agendaItems,
          );

          final subtitleParts = <String>[
            if (effectiveProf != null) effectiveProf,
            if (placeClean != null) placeClean,
            if (conflictMsg != null) conflictMsg,
          ];

          final effPlano = _resolveEffectivePlano(activity, grupo, h);
          final occupied = _occupiedSeatsForDate(h, selectedDate);
          int? maxCap =
              h.tieneCupo && (h.cupoMaximo ?? 0) > 0 ? h.cupoMaximo : null;
          if (maxCap == null && effPlano != null) {
            final activeSeats = effPlano.posiciones
                .where((p) => p.isActive && p.tipo == 'lugar')
                .length;
            if (activeSeats > 0) maxCap = activeSeats;
          }
          final effCupoMax = (maxCap != null && maxCap > 0)
              ? maxCap
              : ((h.cupoMaximo ?? 0) > 0
                  ? h.cupoMaximo!
                  : ((grupo.cupoDisponible ?? 0) > 0
                      ? grupo.cupoDisponible!
                      : 10));
          final int? spots = maxCap != null
              ? (maxCap - occupied.length).clamp(0, maxCap)
              : (h.tieneCupo ? h.cupoDisponible : null);
          final bool tieneCupo = maxCap != null || h.tieneCupo;
          final bool isFull = tieneCupo && spots != null && spots <= 0;
          final bool isPast =
              isToday && start.length >= 5 && nowHm.compareTo(start) >= 0;

          result.add(
            _RescheduleOption(
              key: '${grupo.id}-${eq.id}-${h.id}',
              grupo: grupo,
              equipo: eq,
              horario: h,
              effectivePlano: effPlano,
              effectiveCupoMaximo: effCupoMax,
              title: '$start a $end',
              startHm: start,
              subtitle: subtitleParts.join(' · '),
              professorName: effectiveProf,
              spotsAvailable: spots,
              tieneCupo: tieneCupo,
              isFull: isFull,
              isPast: isPast,
              sameClubConflictLabel: conflictMsg,
              occupiedSeats: occupied,
            ),
          );
        }
      }
    }

    result.sort((a, b) {
      if (a.isPast != b.isPast) {
        // Primero el horario vigente más próximo y hasta el final los que ya pasaron hoy
        return a.isPast ? 1 : -1;
      }
      final t = a.startHm.compareTo(b.startHm);
      if (t != 0) return t;
      return a.subtitle.compareTo(b.subtitle);
    });
    return result;
  }

  void _ensureInitialized(
    ActivityModel activity,
    List<DateTime> allowedDays,
    List<FamilyAgendaItem> agendaItems,
  ) {
    if (_initialized || allowedDays.isEmpty) return;
    _initialized = true;

    DateTime initialDay = allowedDays.first;
    if (widget.item.fechaSesion != null) {
      final parsed = DateTime.tryParse(widget.item.fechaSesion!);
      if (parsed != null) {
        final match = allowedDays.where((d) => _sameDay(d, parsed)).firstOrNull;
        if (match != null) initialDay = match;
      }
    }
    _selectedDate = initialDay;

    final opts = _buildDayOptions(activity, initialDay, agendaItems);
    final currentMatch = opts
        .where((o) =>
            o.horario.id == widget.item.horarioId && o.isSelectable)
        .firstOrNull;
    final chosen =
        currentMatch ?? opts.where((o) => o.isSelectable).firstOrNull;
    _selectedScheduleKey = chosen?.key;

    final origSeat = widget.item.lugarSeleccionado?.trim();
    if (chosen != null) {
      _selectedLugar = _matchValidAvailableSeat(chosen, origSeat);
    }
  }

  void _syncSeatWithOption(_RescheduleOption? opt) {
    if (opt == null) return;
    final needsSeat =
        opt.grupo.requiereSeleccionLugares || opt.effectivePlano != null;
    if (!needsSeat) {
      _selectedLugar = null;
      return;
    }
    // Si ya tenía una cama elegida (por ejemplo su misma cama A1) y existe/está libre en el nuevo día/hora, conservarla por defecto
    final candidate = _selectedLugar ?? widget.item.lugarSeleccionado?.trim();
    _selectedLugar = _matchValidAvailableSeat(opt, candidate);
  }

  void _selectRescheduleDay(
    ActivityModel activity,
    DateTime picked, [
    List<FamilyAgendaItem> agendaItems = const [],
  ]) {
    setState(() {
      _selectedDate = picked;
      final nextOpts = _buildDayOptions(activity, picked, agendaItems);
      final firstOpen = nextOpts.where((o) => o.isSelectable).firstOrNull;
      _selectedScheduleKey = firstOpen?.key;
      _syncSeatWithOption(firstOpen);
    });
  }

  Widget _buildRescheduleOptionCard(
    BuildContext context, {
    required _RescheduleOption opt,
    required bool isSelected,
    required String seatWord,
    required VoidCallback? onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDisabled = !opt.isSelectable;

    late ClStatusBadge badge;
    if (opt.isPast) {
      badge = const ClStatusBadge(
        label: 'Ya pasó',
        variant: ClBadgeVariant.neutral,
        icon: Icons.history_rounded,
      );
    } else if (opt.hasConflict) {
      badge = const ClStatusBadge(
        label: 'Empalma',
        variant: ClBadgeVariant.warning,
        icon: Icons.event_busy_rounded,
      );
    } else if (opt.isFull) {
      badge = const ClStatusBadge(
        label: 'Lleno',
        variant: ClBadgeVariant.error,
      );
    } else if (opt.tieneCupo && opt.spotsAvailable != null) {
      final n = opt.spotsAvailable!;
      badge = ClStatusBadge(
        label: n <= 6
            ? '$n ${n == 1 ? seatWord : "${seatWord}s"}'
            : 'Con lugares',
        variant: n <= 4 ? ClBadgeVariant.warning : ClBadgeVariant.success,
      );
    } else {
      badge = const ClStatusBadge(
        label: 'Con lugares',
        variant: ClBadgeVariant.success,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: ClTokens.space3),
      child: Opacity(
        opacity: (opt.isPast || opt.hasConflict) ? 0.58 : 1.0,
        child: Material(
          color: cs.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
            side: BorderSide(
              color: isSelected ? cs.primary : cs.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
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
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: ClTokens.space3),
                  badge,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveChanges(
    ActivityModel activity,
    _RescheduleOption option,
    DateTime targetDate,
  ) async {
    final needsSeat =
        option.grupo.requiereSeleccionLugares || option.effectivePlano != null;
    if (needsSeat && (_selectedLugar == null || _selectedLugar!.isEmpty)) {
      ToastAlerts.showError(
        context,
        'Elige tu ${_seatNoun(activity)} libre en el mapa antes de guardar.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(activitiesProvider.notifier).reagendarSesion(
            inscripcionId: widget.item.id,
            equipoId: option.equipo.id,
            horarioId: option.horario.id,
            fechaSesion: _ymd(targetDate),
            lugar: needsSeat ? _selectedLugar : null,
          );
      ref.invalidate(familyAgendaProvider);
      if (!mounted) return;
      ToastAlerts.showSuccess(
        context,
        'Tu clase quedó actualizada para ${ClFormatters.friendlyDate(targetDate).toLowerCase()} · ${option.title}',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '').trim();
      ToastAlerts.showError(
        context,
        msg.isNotEmpty ? msg : 'No pudimos actualizar tu horario.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final asyncActivities = ref.watch(activitiesProvider);

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const ClDetailTopBar(title: 'Cambiar horario o lugar'),
          body: asyncActivities.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: cs.primary),
            ),
            error: (_, __) => Center(
              child: Padding(
                padding: const EdgeInsets.all(ClTokens.marginCompact),
                child: ClBanner(
                  title: 'No pudimos cargar los horarios disponibles',
                  message: 'Revisa tu conexión e intenta nuevamente.',
                  variant: ClBannerVariant.error,
                  actionLabel: 'Reintentar',
                  onAction: () =>
                      ref.read(activitiesProvider.notifier).fetchActivities(),
                ),
              ),
            ),
            data: (activities) {
              final cleanTargetName = widget.item.title.split('·').first.trim().toLowerCase();
              final activity = activities
                      .where((a) => a.id == widget.item.actividadId)
                      .firstOrNull ??
                  activities
                      .where((a) =>
                          a.nombre.trim().toLowerCase() == cleanTargetName)
                      .firstOrNull;

              if (activity == null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(ClTokens.marginCompact),
                    child: ClCard(
                      child: Text(
                        'Esta actividad no tiene otros horarios abiertos para cambio en este momento.',
                        style:
                            tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                );
              }

              final agendaItems =
                  ref.watch(familyAgendaProvider).valueOrNull ?? const [];
              final allowedDays = _computeAllowedDays(activity);
              _ensureInitialized(activity, allowedDays, agendaItems);

              final activeDay = _selectedDate ??
                  (allowedDays.isNotEmpty ? allowedDays.first : DateTime.now());
              final allDayOptions =
                  _buildDayOptions(activity, activeDay, agendaItems);

              final profCounts = <String, int>{};
              for (final o in allDayOptions) {
                if (o.professorName != null && o.professorName!.isNotEmpty) {
                  profCounts[o.professorName!] =
                      (profCounts[o.professorName!] ?? 0) + 1;
                }
              }
              final effProf = (profCounts.length > 1 &&
                      _selectedProfessorFilter != null &&
                      profCounts.containsKey(_selectedProfessorFilter))
                  ? _selectedProfessorFilter
                  : null;
              final visibleOptions = effProf != null
                  ? allDayOptions
                      .where((o) => o.professorName == effProf)
                      .toList()
                  : allDayOptions;

              final selectedOpt = visibleOptions
                      .where((o) =>
                          o.key == _selectedScheduleKey && o.isSelectable)
                      .firstOrNull ??
                  visibleOptions.where((o) => o.isSelectable).firstOrNull;

              final seatWord = _seatNoun(activity);
              final needsSeat = selectedOpt != null &&
                  (selectedOpt.grupo.requiereSeleccionLugares ||
                      selectedOpt.effectivePlano != null);
              if (needsSeat && _selectedLugar != null) {
                _selectedLugar =
                    _matchValidAvailableSeat(selectedOpt, _selectedLugar);
              }

              final canSubmit = !_isSaving &&
                  selectedOpt != null &&
                  selectedOpt.isSelectable &&
                  (!needsSeat ||
                      (_selectedLugar != null && _selectedLugar!.isNotEmpty));

              double stickyRescheduleHeaderHeight = 58.0;
              if (allowedDays.isNotEmpty) {
                stickyRescheduleHeaderHeight += 74.0;
              }
              if (profCounts.length > 1) {
                stickyRescheduleHeaderHeight += 46.0;
              }
              int maxRescheduleAcrossDays = visibleOptions.length;
              for (final d in allowedDays) {
                final cnt = _buildDayOptions(activity, d, agendaItems).length;
                if (cnt > maxRescheduleAcrossDays) {
                  maxRescheduleAcrossDays = cnt;
                }
              }
              final minRescheduleViewport = needsSeat
                  ? 220.0
                  : (MediaQuery.of(context).size.height -
                          stickyRescheduleHeaderHeight -
                          180.0)
                      .clamp(220.0, 820.0);

              return Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        if (widget.item.fechaFinPlan != null ||
                            widget.item.numSesion != null)
                          SliverToBoxAdapter(
                            child: ResponsiveContainer(
                              padding: 0,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  ClTokens.marginCompact,
                                  ClTokens.space3,
                                  ClTokens.marginCompact,
                                  ClTokens.space3,
                                ),
                                child: ClBanner(
                                  title: widget.item.numSesion != null &&
                                          widget.item.totalSesionesPlan != null
                                      ? 'Sesión ${widget.item.numSesion} de ${widget.item.totalSesionesPlan} · ${widget.item.planNombre ?? "Tu plan"}'
                                      : (widget.item.planNombre ??
                                          'Cambio sin costo dentro de tu vigencia'),
                                  message: widget.item.fechaFinPlan != null &&
                                          DateTime.tryParse(
                                                  widget.item.fechaFinPlan!) !=
                                              null
                                      ? 'Puedes elegir otro día, otra hora y/u otra $seatWord disponible hasta el ${ClFormatters.shortDate(DateTime.parse(widget.item.fechaFinPlan!))}.'
                                      : 'Elige cualquier día, hora o $seatWord con disponibilidad.',
                                  variant: ClBannerVariant.info,
                                ),
                              ),
                            ),
                          ),

                        // Encabezado fijo (Sticky) con días y tira de profesores
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: ClStickyHeaderDelegate(
                            extentHeight: stickyRescheduleHeaderHeight,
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
                                          ? cs.outlineVariant
                                              .withValues(alpha: 0.6)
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
                                    padding: const EdgeInsets.fromLTRB(
                                      ClTokens.marginCompact,
                                      6.0,
                                      ClTokens.marginCompact,
                                      8.0,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          ClFormatters.friendlyDate(activeDay)
                                              .toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.clType.eyebrow
                                              .copyWith(color: cl.accent),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          '1. Elige el día y horario',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: (isPinned
                                                  ? tt.titleMedium
                                                  : tt.headlineSmall)
                                              ?.copyWith(color: cs.onSurface),
                                        ),
                                        if (allowedDays.isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          ClDayPicker(
                                            days: allowedDays,
                                            selectedDay: activeDay,
                                            pageProgress: _dayPageProgress,
                                            daysWithClasses:
                                                allowedDays.map(_ymd).toSet(),
                                            onDaySelected: (picked) =>
                                                _selectRescheduleDay(
                                                    activity,
                                                    picked,
                                                    agendaItems),
                                          ),
                                        ],
                                        if (profCounts.length > 1) ...[
                                          const SizedBox(height: 10),
                                          ClProfessorFilterBar(
                                            professorCounts: profCounts,
                                            selectedProfessor: effProf,
                                            totalSchedulesCount:
                                                allDayOptions.length,
                                            onSelected: (pickedProf) {
                                              setState(() {
                                                _selectedProfessorFilter =
                                                    pickedProf;
                                                final nextVisible = pickedProf ==
                                                        null
                                                    ? allDayOptions
                                                    : allDayOptions
                                                        .where((o) =>
                                                            o.professorName ==
                                                            pickedProf)
                                                        .toList();
                                                final firstOpen = nextVisible
                                                    .where(
                                                        (o) => o.isSelectable)
                                                    .firstOrNull;
                                                _selectedScheduleKey =
                                                    firstOpen?.key;
                                                _syncSeatWithOption(firstOpen);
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

                        SliverToBoxAdapter(
                          child: ResponsiveContainer(
                            padding: 0,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                ClTokens.marginCompact,
                                ClTokens.space3,
                                ClTokens.marginCompact,
                                ClTokens.space7,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (allowedDays.isNotEmpty)
                                    ClExpandableDayPageView(
                                      days: allowedDays,
                                      selectedDay: activeDay,
                                      pageProgressNotifier: _dayPageProgress,
                                      minViewportHeight: minRescheduleViewport,
                                      initialEstimatedHeight:
                                          (maxRescheduleAcrossDays.clamp(1, 20) *
                                                  90.0) +
                                              8.0,
                                      onDayChanged: (picked) =>
                                          _selectRescheduleDay(
                                              activity, picked, agendaItems),
                                      dayBuilder: (pageCtx, pageDay, _) {
                                        final isCurrentDay =
                                            _sameDay(pageDay, activeDay);
                                        final pageAll = isCurrentDay
                                            ? allDayOptions
                                            : _buildDayOptions(
                                                activity, pageDay, agendaItems);
                                        final pageProfs = <String, int>{};
                                        for (final o in pageAll) {
                                          if (o.professorName != null &&
                                              o.professorName!.isNotEmpty) {
                                            pageProfs[o.professorName!] =
                                                (pageProfs[o.professorName!] ??
                                                        0) +
                                                    1;
                                          }
                                        }
                                        final pageEffProf = (pageProfs.length >
                                                    1 &&
                                                _selectedProfessorFilter !=
                                                    null &&
                                                pageProfs.containsKey(
                                                    _selectedProfessorFilter))
                                            ? _selectedProfessorFilter
                                            : null;
                                        final pageOpts = pageEffProf != null
                                            ? pageAll
                                                .where((o) =>
                                                    o.professorName ==
                                                    pageEffProf)
                                                .toList()
                                            : pageAll;

                                        if (pageOpts.isEmpty) {
                                          return ClCard(
                                            child: Text(
                                              'No hay horarios en este día.',
                                              style: tt.bodyMedium?.copyWith(
                                                  color: cs.onSurfaceVariant),
                                            ),
                                          );
                                        }

                                        final pageSelected = isCurrentDay
                                            ? selectedOpt
                                            : pageOpts
                                                .where((o) => o.isSelectable)
                                                .firstOrNull;

                                        return Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: pageOpts
                                              .map(
                                                (opt) =>
                                                    _buildRescheduleOptionCard(
                                                  pageCtx,
                                                  opt: opt,
                                                  isSelected:
                                                      pageSelected?.key ==
                                                              opt.key &&
                                                          opt.isSelectable,
                                                  seatWord: seatWord,
                                                  onTap: () => setState(() {
                                                    _selectedDate = pageDay;
                                                    _selectedScheduleKey =
                                                        opt.key;
                                                    _syncSeatWithOption(opt);
                                                  }),
                                                ),
                                              )
                                              .toList(),
                                        );
                                      },
                                    )
                                  else
                                    ClCard(
                                      child: Text(
                                        'No hay horarios en este día.',
                                        style: tt.bodyMedium?.copyWith(
                                            color: cs.onSurfaceVariant),
                                      ),
                                    ),

                                  // 2. Mapa de camas/lugares sin scroll horizontal
                                  if (needsSeat) ...[
                                    const SizedBox(height: ClTokens.space5),
                                    Text(
                                      '2. Elige tu $seatWord',
                                      style: tt.headlineSmall
                                          ?.copyWith(color: cs.onSurface),
                                    ),
                                    const SizedBox(height: ClTokens.space3),
                                    ClCard(
                                      padding: const EdgeInsets.all(
                                          ClTokens.space6),
                                      child: Column(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 20,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.surfaceContainerHigh,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      ClTokens.radiusFull),
                                            ),
                                            child: Text(
                                              'INSTRUCTOR',
                                              style: context.clType.eyebrow
                                                  .copyWith(
                                                color: cs.onSurfaceVariant,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(
                                              height: ClTokens.space5),
                                          if (selectedOpt.effectivePlano !=
                                                  null &&
                                              selectedOpt.effectivePlano!
                                                  .posiciones.isNotEmpty)
                                            _buildResponsiveSeatMatrix(
                                              context,
                                              selectedOpt.effectivePlano!,
                                              selectedOpt.occupiedSeats,
                                            )
                                          else
                                            _buildNumericGrid(
                                              context,
                                              selectedOpt.effectiveCupoMaximo,
                                              selectedOpt.occupiedSeats,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      ClTokens.marginCompact,
                      ClTokens.space3,
                      ClTokens.marginCompact,
                      MediaQuery.of(context).padding.bottom + ClTokens.space4,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surface.withValues(alpha: 0.94),
                      border: Border(
                        top: BorderSide(color: cs.outlineVariant),
                      ),
                    ),
                    child: SizedBox(
                      height: ClTokens.buttonHeight,
                      child: FilledButton(
                        onPressed: canSubmit
                            ? () => _saveChanges(
                                  activity,
                                  selectedOpt,
                                  activeDay,
                                )
                            : null,
                        child: Text(
                          _isSaving
                              ? 'Guardando cambio...'
                              : (needsSeat && _selectedLugar != null
                                  ? 'Guardar cambio · $seatWord $_selectedLugar'
                                  : 'Guardar cambio'),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveSeatMatrix(
    BuildContext context,
    ActivityAreaPlanoModel plano,
    List<String> ocupados,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final hasCol0 = plano.posiciones.any(
      (p) =>
          p.columnaIndex == 0 &&
          p.tipo != 'instructor' &&
          p.tipo != 'vacio' &&
          p.isActive,
    );
    final visibleCols = List<int>.generate(plano.columnas, (c) => c)
        .where((c) => c != 0 || hasCol0)
        .toList();
    if (visibleCols.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final cols = visibleCols.length;
        const gap = 8.0;
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 300.0;
        final cellW = ((w - gap * (cols - 1)) / cols).clamp(38.0, 56.0);
        final cellH = (cellW * 1.24).clamp(52.0, 68.0);

        return Column(
          children: List.generate(plano.filas, (rIdx) {
            return Padding(
              padding:
                  EdgeInsets.only(bottom: rIdx == plano.filas - 1 ? 0 : 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < visibleCols.length; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    Builder(builder: (_) {
                      final colIdx = visibleCols[i];
                      final pos = plano.posiciones
                          .where((p) =>
                              p.filaIndex == rIdx && p.columnaIndex == colIdx)
                          .firstOrNull;
                      if (pos == null ||
                          !pos.isActive ||
                          pos.tipo == 'vacio' ||
                          pos.tipo == 'instructor') {
                        return SizedBox(width: cellW, height: cellH);
                      }
                      final label = pos.etiqueta;
                      final occ = ocupados
                          .any((s) => s.toLowerCase() == label.toLowerCase());
                      final sel = _selectedLugar?.toLowerCase() ==
                          label.toLowerCase();
                      return _buildSeatCell(
                        cs: cs,
                        tt: tt,
                        label: label,
                        width: cellW,
                        height: cellH,
                        occupied: occ,
                        selected: sel,
                      );
                    }),
                  ],
                ],
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildNumericGrid(
    BuildContext context,
    int count,
    List<String> ocupados,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: List.generate(count.clamp(1, 30), (i) {
        final label = '${i + 1}';
        final occ = ocupados.contains(label);
        final sel = _selectedLugar == label;
        return _buildSeatCell(
          cs: cs,
          tt: tt,
          label: label,
          width: 50,
          height: 62,
          occupied: occ,
          selected: sel,
        );
      }),
    );
  }

  Widget _buildSeatCell({
    required ColorScheme cs,
    required TextTheme tt,
    required String label,
    required double width,
    required double height,
    required bool occupied,
    required bool selected,
  }) {
    final bg = occupied
        ? cs.surfaceContainerHigh
        : (selected ? cs.primary : cs.surfaceContainerLow);
    final fg = occupied
        ? cs.onSurface.withValues(alpha: 0.35)
        : (selected ? cs.onPrimary : cs.onSurface);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
      child: InkWell(
        onTap: occupied ? null : () => setState(() => _selectedLugar = label),
        borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
        child: Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
            border: occupied
                ? null
                : Border.all(
                    color: selected ? cs.primary : cs.outline,
                    width: selected ? 2 : 1,
                  ),
          ),
          child: Text(
            label,
            style: tt.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
