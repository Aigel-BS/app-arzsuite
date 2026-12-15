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
  int? _selectedGroupId;
  String? _selectedScheduleKey; // "equipoId-horarioId" o "equipoId-null"
  int _selectedWeekdayFilter = 0;

  @override
  void initState() {
    super.initState();
    _initDefaultSelection();
  }

  void _initDefaultSelection() {
    final grupos = widget.activity.grupos;
    if (grupos.isEmpty) return;

    ActivityGroupModel? firstAvailable;
    for (final g in grupos) {
      final full = g.tieneCupo && (g.cupoDisponible ?? 0) <= 0;
      if (!full) {
        firstAvailable = g;
        break;
      }
    }
    firstAvailable ??= grupos.first;
    _selectedGroupId = firstAvailable.id;

    final upcomingDays = _computeUpcomingWeekdays(firstAvailable);
    if (upcomingDays.isNotEmpty) {
      _selectedWeekdayFilter = upcomingDays.first['weekday'] as int;
    }

    final options = _buildSessionOptions(
      firstAvailable,
      weekdayFilter:
          (widget.activity.tieneCosto ||
                  firstAvailable.requiereSeleccionLugares) &&
              upcomingDays.isNotEmpty
              ? _selectedWeekdayFilter
              : null,
    );
    final firstOpen = options.where((o) => !o.isFull).firstOrNull;
    if (firstOpen != null) {
      _selectedScheduleKey = firstOpen.key;
    }
  }

  List<Map<String, dynamic>> _computeUpcomingWeekdays(
    ActivityGroupModel grupo,
  ) {
    final Map<int, String> latestEndByDay = {};
    for (final eq in grupo.equipos) {
      for (final h in eq.horarios) {
        if (h.diaSemana >= 1 && h.diaSemana <= 7) {
          final endStr =
              h.horaFin.length >= 5 ? h.horaFin.substring(0, 5) : '23:59';
          final prev = latestEndByDay[h.diaSemana];
          if (prev == null || endStr.compareTo(prev) > 0) {
            latestEndByDay[h.diaSemana] = endStr;
          }
        }
      }
    }
    if (latestEndByDay.isEmpty) return [];

    final now = DateTime.now();
    final nowHm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final List<Map<String, dynamic>> result = [];
    for (int i = 0; i < 8; i++) {
      final d = DateTime(now.year, now.month, now.day).add(Duration(days: i));
      final latestEnd = latestEndByDay[d.weekday];
      if (latestEnd == null) continue;
      if (i == 0 && nowHm.compareTo(latestEnd) >= 0) {
        continue; // Las clases de hoy ya terminaron; su próxima sesión es la semana entrante
      }
      if (!result.any((r) => r['weekday'] == d.weekday)) {
        result.add({'date': d, 'weekday': d.weekday});
      }
    }
    return result;
  }

  List<_SessionOption> _buildSessionOptions(
    ActivityGroupModel grupo, {
    int? weekdayFilter,
  }) {
    final List<_SessionOption> list = [];
    final isTeamBlock = widget.activity.tipo == 'deporte_equipo';

    if (isTeamBlock) {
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
        final sortedDays = daysSet.toList()..sort();
        final daysLabel = _formatDaysCompact(sortedDays);
        final timeRange = (startStr != null && endStr != null)
            ? '$startStr a $endStr'
            : (startStr ?? 'Horario variable');
        final title = daysLabel.isNotEmpty
            ? '$daysLabel · $timeRange'
            : ClFormatters.activityName(eq.nombre);
        final subtitleParts = <String>[];
        if (prof?.trim().isNotEmpty == true) {
          subtitleParts.add(ClFormatters.professorName(prof));
        } else if (eq.nombre.trim().isNotEmpty) {
          subtitleParts.add(ClFormatters.activityName(eq.nombre));
        }
        if (area?.trim().isNotEmpty == true) {
          subtitleParts.add(area!.trim());
        }
        final int? spots = grupo.tieneCupo ? grupo.cupoDisponible : null;
        final bool full = grupo.tieneCupo && (spots ?? 0) <= 0;

        list.add(
          _SessionOption(
            key: '${eq.id}-null',
            grupo: grupo,
            equipo: eq,
            horario: eq.horarios.isNotEmpty ? eq.horarios.first : null,
            title: title,
            subtitle: subtitleParts.join(' · '),
            spotsAvailable: spots,
            tieneCupo: grupo.tieneCupo,
            isFull: full,
            weekdays: sortedDays,
          ),
        );
      }
      return list;
    }

    // Actividades individuales / grupales: agrupar por horario o mostrar las sesiones del día
    for (final eq in grupo.equipos) {
      for (final h in eq.horarios) {
        if (weekdayFilter != null &&
            weekdayFilter > 0 &&
            h.diaSemana != weekdayFilter) {
          continue;
        }
        final start =
            h.horaInicio.length >= 5 ? h.horaInicio.substring(0, 5) : h.horaInicio;
        final end =
            h.horaFin.length >= 5 ? h.horaFin.substring(0, 5) : h.horaFin;
        final dayLabel = _formatDaysCompact([h.diaSemana]);
        final title = weekdayFilter != null
            ? '$start a $end'
            : '$dayLabel · $start a $end';

        final profClean = h.profesorName?.trim().isNotEmpty == true
            ? ClFormatters.professorName(h.profesorName)
            : null;
        final placeClean = h.areaName?.trim().isNotEmpty == true
            ? h.areaName!.trim()
            : (h.lugar?.trim().isNotEmpty == true ? h.lugar!.trim() : null);

        final subtitleParts = <String>[
          if (profClean != null && profClean != 'Por asignar') profClean,
          if (placeClean != null) placeClean,
        ];

        final int? spots = h.tieneCupo
            ? h.cupoDisponible
            : (grupo.tieneCupo ? grupo.cupoDisponible : null);
        final bool tieneCupo = h.tieneCupo || grupo.tieneCupo;
        final bool full = tieneCupo && spots != null && spots <= 0;

        list.add(
          _SessionOption(
            key: '${eq.id}-${h.id}',
            grupo: grupo,
            equipo: eq,
            horario: h,
            title: title,
            subtitle: subtitleParts.join(' · '),
            spotsAvailable: spots,
            tieneCupo: tieneCupo,
            isFull: full,
            weekdays: [h.diaSemana],
          ),
        );
      }
    }

    list.sort((a, b) {
      final da = a.weekdays.isNotEmpty ? a.weekdays.first : 9;
      final db = b.weekdays.isNotEmpty ? b.weekdays.first : 9;
      if (da != db) return da.compareTo(db);
      return a.title.compareTo(b.title);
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
    ActivityGroupModel? activeGroup;
    if (_selectedGroupId != null) {
      activeGroup = grupos.where((g) => g.id == _selectedGroupId).firstOrNull;
    }
    activeGroup ??= grupos.firstOrNull;

    final upcomingWeekdays = activeGroup != null
        ? _computeUpcomingWeekdays(activeGroup)
        : <Map<String, dynamic>>[];

    final useDayTabs =
        (widget.activity.tieneCosto ||
            (activeGroup?.requiereSeleccionLugares ?? false)) &&
        upcomingWeekdays.length > 1;

    if (useDayTabs &&
        !upcomingWeekdays.any((d) => d['weekday'] == _selectedWeekdayFilter)) {
      _selectedWeekdayFilter = upcomingWeekdays.first['weekday'] as int;
    }

    final sessionOptions = activeGroup != null
        ? _buildSessionOptions(
            activeGroup,
            weekdayFilter: useDayTabs ? _selectedWeekdayFilter : null,
          )
        : <_SessionOption>[];

    final selectedOption = sessionOptions
            .where((o) => o.key == _selectedScheduleKey)
            .firstOrNull ??
        sessionOptions.where((o) => !o.isFull).firstOrNull;

    final resolvedBanner =
        ApiEndpoints.resolveMediaUrl(widget.activity.bannerUrl);
    final cleanTitle = ClFormatters.activityName(widget.activity.nombre);
    final eyebrow =
        '${_categoryEyebrow(widget.activity)} · ${_audienceEyebrow(activeGroup)}';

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
    final whereSubtitle = widget.activity.descripcion?.trim().isNotEmpty == true
        ? widget.activity.descripcion!.trim()
        : 'Exclusivo para socios';

    final requiresSeat = activeGroup?.requiereSeleccionLugares ?? false;
    final seatWord = _seatNoun(widget.activity);
    final profileForCta = ref.watch(profileProvider).valueOrNull;
    final hasFamilyMembers =
        (profileForCta?.associatedMembers.isNotEmpty ?? false);
    final primaryCtaLabel = requiresSeat
        ? (hasFamilyMembers
            ? 'Continuar · elegir ${_seatNounPlural(widget.activity)}'
            : 'Elegir mi $seatWord')
        : 'Inscribirme';

    DateTime? selectedSessionDate;
    if (useDayTabs) {
      selectedSessionDate = upcomingWeekdays
          .where((d) => d['weekday'] == _selectedWeekdayFilter)
          .map((d) => d['date'] as DateTime)
          .firstOrNull;
    }
    if (selectedSessionDate == null &&
        selectedOption != null &&
        selectedOption.weekdays.isNotEmpty) {
      final targetWd = selectedOption.weekdays.first;
      final endHm = selectedOption.horario != null &&
              selectedOption.horario!.horaFin.length >= 5
          ? selectedOption.horario!.horaFin.substring(0, 5)
          : '23:59';
      final now = DateTime.now();
      final nowHm =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      for (int i = 0; i < 8; i++) {
        final cand =
            DateTime(now.year, now.month, now.day).add(Duration(days: i));
        if (cand.weekday == targetWd) {
          if (i == 0 && nowHm.compareTo(endHm) >= 0) continue;
          selectedSessionDate = cand;
          break;
        }
      }
    }

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ResponsiveContainer(
                    padding: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Portada con foto 420 px + botones flotantes (← y ♡) (Hood 3.3 / 3.7)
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
                                        .read(
                                            favoriteActivityIdsProvider.notifier)
                                        .toggle(widget.activity.id),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // 2. Contenido que sube 24 px sobre el fundido
                        Transform.translate(
                          offset: const Offset(0, -ClTokens.heroOverlapNext),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: ClTokens.marginCompact,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Tarjeta de metadatos (Dónde, Público, Costo)
                                ClCard(
                                  padding: EdgeInsets.zero,
                                  child: Column(
                                    children: [
                                      ClListItem(
                                        icon: Icons.location_on_outlined,
                                        title: whereTitle,
                                        subtitle: whereSubtitle,
                                      ),
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.groups_outlined,
                                        title: _audienceLabel(activeGroup),
                                      ),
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
                                                ? (widget.activity.planes.length > 1
                                                    ? '${widget.activity.planes.map((p) => p.nombre).join(" · ")} · eliges tu $seatWord por sesión'
                                                    : 'Eliges tu $seatWord en el mapa para la sesión')
                                                : (widget.activity.planes.length > 1
                                                    ? widget.activity.planes.map((p) => p.nombre).join(' · ')
                                                    : 'Pago en la app, kiosco o recepción'))
                                            : 'Incluida en tu membresía',
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: ClTokens.space7),

                                // Encabezado de sección de horarios / grupos (3.3 / 3.7)
                                Text(
                                  useDayTabs && selectedSessionDate != null
                                      ? ClFormatters.friendlyDate(
                                              selectedSessionDate)
                                          .toUpperCase()
                                      : 'HORARIOS',
                                  style: context.clType.eyebrow.copyWith(
                                    color: cl.accent,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.activity.tieneCosto || requiresSeat
                                      ? 'Elige un horario'
                                      : 'Elige un grupo',
                                  style: tt.headlineSmall?.copyWith(
                                    color: cs.onSurface,
                                  ),
                                ),

                                // Si hay múltiples grupos (ej. Principiantes / Avanzados), chips para elegir grupo
                                if (grupos.length > 1) ...[
                                  const SizedBox(height: ClTokens.space4),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: grupos.map((g) {
                                        final selected =
                                            g.id == activeGroup?.id;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            right: ClTokens.space3,
                                          ),
                                          child: ClFilterChip(
                                            label: ClFormatters.activityName(
                                              g.nombre,
                                            ),
                                            selected: selected,
                                            onTap: () {
                                              setState(() {
                                                _selectedGroupId = g.id;
                                                final up =
                                                    _computeUpcomingWeekdays(g);
                                                if (up.isNotEmpty) {
                                                  _selectedWeekdayFilter =
                                                      up.first['weekday'] as int;
                                                }
                                                final opts =
                                                    _buildSessionOptions(
                                                  g,
                                                  weekdayFilter:
                                                      (widget.activity
                                                                  .tieneCosto ||
                                                              g.requiereSeleccionLugares) &&
                                                          up.isNotEmpty
                                                      ? _selectedWeekdayFilter
                                                      : null,
                                                );
                                                _selectedScheduleKey = opts
                                                    .where((o) => !o.isFull)
                                                    .firstOrNull
                                                    ?.key;
                                              });
                                            },
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ],

                                // Selector de día estilo ClDayPicker cuando aplica por sesión
                                if (useDayTabs) ...[
                                  const SizedBox(height: ClTokens.space4),
                                  ClDayPicker(
                                    days: upcomingWeekdays
                                        .map((d) => d['date'] as DateTime)
                                        .toList(),
                                    selectedDay: (upcomingWeekdays.firstWhere(
                                      (d) =>
                                          d['weekday'] ==
                                          _selectedWeekdayFilter,
                                      orElse: () => upcomingWeekdays.first,
                                    )['date']) as DateTime,
                                    daysWithClasses: upcomingWeekdays
                                        .map((d) {
                                          final dt = d['date'] as DateTime;
                                          return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                                        })
                                        .toSet(),
                                    onDaySelected: (picked) {
                                      setState(() {
                                        _selectedWeekdayFilter = picked.weekday;
                                        if (activeGroup != null) {
                                          final opts = _buildSessionOptions(
                                            activeGroup,
                                            weekdayFilter: picked.weekday,
                                          );
                                          _selectedScheduleKey = opts
                                              .where((o) => !o.isFull)
                                              .firstOrNull
                                              ?.key;
                                        }
                                      });
                                    },
                                  ),
                                ],

                                const SizedBox(height: ClTokens.space4),

                                if (sessionOptions.isEmpty)
                                  ClCard(
                                    child: Text(
                                      'Por el momento no hay horarios disponibles para esta actividad.',
                                      style: tt.bodyMedium?.copyWith(
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  )
                                else
                                  ...sessionOptions.map((opt) {
                                    final isSelected =
                                        selectedOption?.key == opt.key &&
                                            !opt.isFull;
                                    late ClStatusBadge statusBadge;
                                    if (opt.isFull) {
                                      statusBadge = const ClStatusBadge(
                                        label: 'Lleno',
                                        variant: ClBadgeVariant.error,
                                      );
                                    } else if (opt.tieneCupo &&
                                        opt.spotsAvailable != null) {
                                      final n = opt.spotsAvailable!;
                                      final unitWord = requiresSeat
                                          ? (n == 1 ? seatWord : '${seatWord}s')
                                          : (n == 1 ? 'lugar' : 'lugares');
                                      statusBadge = ClStatusBadge(
                                        label: n <= 6
                                            ? '$n $unitWord'
                                            : 'Con lugares',
                                        variant: n <= 4
                                            ? ClBadgeVariant.warning
                                            : ClBadgeVariant.success,
                                      );
                                    } else {
                                      statusBadge = const ClStatusBadge(
                                        label: 'Con lugares',
                                        variant: ClBadgeVariant.success,
                                      );
                                    }

                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: ClTokens.space3,
                                      ),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 150),
                                        decoration: BoxDecoration(
                                          color: cs.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(
                                            ClTokens.radiusLargeIncreased,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? cs.primary
                                                : cs.outlineVariant,
                                            width: isSelected ? 2 : 1,
                                          ),
                                          boxShadow: ClTokens.elevationLevel1(
                                            Theme.of(context).brightness ==
                                                Brightness.dark,
                                          ),
                                        ),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              ClTokens.radiusLargeIncreased,
                                            ),
                                            onTap: opt.isFull
                                                ? null
                                                : () => setState(() =>
                                                    _selectedScheduleKey =
                                                        opt.key),
                                            child: Padding(
                                              padding: const EdgeInsets.all(
                                                ClTokens.space5,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          opt.title,
                                                          style: tt.titleSmall
                                                              ?.copyWith(
                                                            color: opt.isFull
                                                                ? cs.onSurface
                                                                    .withValues(
                                                                        alpha:
                                                                            0.45)
                                                                : cs.onSurface,
                                                          ),
                                                        ),
                                                        if (opt.subtitle
                                                            .isNotEmpty) ...[
                                                          const SizedBox(
                                                              height: 2),
                                                          Text(
                                                            opt.subtitle,
                                                            style: tt.bodySmall
                                                                ?.copyWith(
                                                              color: cs
                                                                  .onSurfaceVariant,
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(
                                                      width: ClTokens.space3),
                                                  statusBadge,
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),

                                const SizedBox(height: ClTokens.space6),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                                  !selectedOption.isFull &&
                                  activeGroup != null
                              ? () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => _ActivityEnrollmentWizard(
                                        activity: widget.activity,
                                        group: activeGroup!,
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
                      if (selectedOption == null || selectedOption.isFull) ...[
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
                              'Elige un horario con lugares disponibles',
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
  final String subtitle;
  final int? spotsAvailable;
  final bool tieneCupo;
  final bool isFull;
  final List<int> weekdays;

  const _SessionOption({
    required this.key,
    required this.grupo,
    required this.equipo,
    required this.horario,
    required this.title,
    required this.subtitle,
    required this.spotsAvailable,
    required this.tieneCupo,
    required this.isFull,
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

  @override
  void initState() {
    super.initState();
    final needsSeat = widget.group.requiereSeleccionLugares;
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

  void _toggleBeneficiarySelection(_BeneficiaryEntry m) {
    if (!_isEligibleMember(m)) return;
    setState(() {
      _pendingEnrollmentData = null;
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
      _pendingEnrollmentData = null;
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
    if (b.entityId != 0) {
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
        final metaParts = <String>[
          if (pl.descripcion != null && pl.descripcion!.trim().isNotEmpty)
            pl.descripcion!.trim(),
          if ((pl.descripcion == null || pl.descripcion!.trim().isEmpty) &&
              pl.numClases != null &&
              pl.numClases! > 0)
            '${pl.numClases} ${pl.numClases == 1 ? "clase" : "clases"}',
          if ((pl.descripcion == null || pl.descripcion!.trim().isEmpty) &&
              pl.vigenciaDias != null &&
              pl.vigenciaDias! > 0)
            'vigencia ${pl.vigenciaDias} días',
        ];
        return <String, dynamic>{
          'id': pl.id,
          'vigencia_dias': pl.vigenciaDias,
          'title': pl.nombre,
          'subtitle': metaParts.isNotEmpty
              ? metaParts.join(' · ')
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
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;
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

      // Si ya se había creado la inscripción en un intento previo donde solo falló el cargo bancario, reutilizarla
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
                  vigenciaDias: hasCost ? selectedVigenciaDias : null,
                  montoTotal: hasCost ? pkgTotal : null,
                  resumenPaquete: hasCost ? pkgSummary : null,
                  paymentMode: paymentMode,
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
        await ref.read(activitiesProvider.notifier).fetchActivities();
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
        if (_enrollmentError != null) {
          ctaLabel = 'Intentar de nuevo';
        } else if (hasCost) {
          if (_paymentMethod == 'kiosk') {
            ctaLabel = requiredSeats > 1
                ? 'Apartar $_seatWordPlural'
                : 'Apartar mi $_seatWord';
          } else if (_paymentMethod == 'titular_request' || !canPayHere) {
            final titularFirst = titularName.split(' ').first;
            ctaLabel = 'Enviar solicitud a $titularFirst';
          } else {
            ctaLabel = 'Pagar \$$pkgTotal';
          }
        } else {
          ctaLabel = selectedCount > 1
              ? 'Confirmar $selectedCount inscripciones'
              : 'Confirmar inscripción';
        }
        ctaEnabled = selectedCount > 0 && !_isSubmitting;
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
    final plano = h?.plano;
    final ocupados = h?.lugaresOcupados ?? widget.session.equipo.lugaresOcupados;
    final cupoMax = h?.cupoMaximo ?? widget.group.cupoDisponible ?? 10;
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        children: List.generate(plano.filas, (filaIdx) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(plano.columnas, (colIdx) {
                if (colIdx == 0) {
                  final hasSeatsCol0 = plano.posiciones.any(
                    (p) =>
                        p.columnaIndex == 0 &&
                        p.tipo != 'instructor' &&
                        p.tipo != 'vacio' &&
                        p.isActive,
                  );
                  if (!hasSeatsCol0) return const SizedBox.shrink();
                }

                final pos = plano.posiciones
                    .where((p) =>
                        p.filaIndex == filaIdx && p.columnaIndex == colIdx)
                    .firstOrNull;

                if (pos == null ||
                    !pos.isActive ||
                    pos.tipo == 'vacio' ||
                    pos.tipo == 'instructor') {
                  return const SizedBox(width: 56, height: 68);
                }

                final label = pos.etiqueta;
                final occupied = ocupados.contains(label);
                final selected = _selectedLugares.contains(label);

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: _SeatPillCell(
                    label: label,
                    isOccupied: occupied,
                    isSelected: selected,
                    onTap: occupied
                        ? null
                        : () => _toggleSeatSelection(label, requiredCount),
                  ),
                );
              }),
            ),
          );
        }),
      ),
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
                      onTap: () => setState(() => _selectedPackageIdx = i),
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
                      _pendingEnrollmentData = null;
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
                        _pendingEnrollmentData = null;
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
                      _pendingEnrollmentData = null;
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
    final hasUnlockedCards = walletState.isSessionValid && savedCards.isNotEmpty;
    // Siempre mostrar el formulario de tarjeta (PAN, titular, MM/AA, CVV) cuando aún no se han desbloqueado tarjetas guardadas o cuando el socio eligió usar/guardar otra tarjeta
    final isUsingNewCard =
        !hasUnlockedCards || _paymentMethod == 'card_new';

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
                        ? 'Encontramos tarjetas guardadas asociadas a este celular.'
                        : 'Aún no hay tarjetas guardadas con este celular (puedes pagar con tarjeta nueva abajo).',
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
                                  final hasDraftNewCard = _cardNumberCtrl.text
                                          .replaceAll(RegExp(r'\D'), '')
                                          .isNotEmpty ||
                                      _saveNewCardForFuture;
                                  setState(() {
                                    if (hasDraftNewCard || loaded.isEmpty) {
                                      _paymentMethod = 'card_new';
                                      _saveNewCardForFuture = true;
                                    } else {
                                      _paymentMethod = 'card_saved';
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

  const _SeatPillCell({
    required this.label,
    required this.isOccupied,
    required this.isSelected,
    this.onTap,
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
            width: 52,
            height: 68,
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

            return Container(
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
