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
import 'package:app_arzsuite/features/activities/views/activity_subscription_view.dart';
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

class _ActivitiesListViewState extends ConsumerState<ActivitiesListView> {
  final Set<int> _selectedWeekdays = {}; // 1 = Lun ... 6 = Sáb, 7 = Dom
  String? _selectedTimeSlot; // 'Mañana' | 'Tarde' | 'Noche'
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
    if (_selectedWeekdays.isNotEmpty) count++;
    if (_selectedTimeSlot != null) count++;
    if (_selectedAudience != null) count++;
    if (_selectedClub != null) count++;
    return count;
  }

  bool get _hasAnyFilter =>
      _sheetFilterCount > 0 || _onlyToday || _onlyFavorites;

  void _resetFilters() {
    setState(() {
      _selectedWeekdays.clear();
      _selectedTimeSlot = null;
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

  static bool _matchesTimeSlot(ActivityModel activity, String slot) {
    for (final g in activity.grupos) {
      for (final eq in g.equipos) {
        for (final h in eq.horarios) {
          final hour = _parseStartHour(h.horaInicio);
          if (hour == null) continue;
          if (slot == 'Mañana' && hour < 12) return true;
          if (slot == 'Tarde' && hour >= 12 && hour < 18) return true;
          if (slot == 'Noche' && hour >= 18) return true;
        }
      }
    }
    return false;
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

  static String _buildTileSubtitle(ActivityModel activity) {
    final Set<int> days = {};
    String? earliestTime;
    String? firstArea;
    for (final g in activity.grupos) {
      for (final eq in g.equipos) {
        for (final h in eq.horarios) {
          if (h.diaSemana >= 1 && h.diaSemana <= 7) {
            days.add(h.diaSemana);
          }
          if (h.horaInicio.length >= 5) {
            final t = h.horaInicio.substring(0, 5);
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
    if (days.isNotEmpty) {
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
    String? audience,
    String? club,
    required bool onlyToday,
    required bool onlyFavorites,
    required Set<int> favoriteIds,
    required String query,
    required dynamic profile,
  }) {
    final todayWeekday = DateTime.now().weekday;
    final normQuery = _normalizeSearch(query);
    final bool anyNameMatchesQuery = normQuery.isNotEmpty &&
        activities.any((a) => _normalizeSearch(a.nombre).contains(normQuery));

    return activities.where((activity) {
      final bool hasClubAccess = profile == null ||
          profile.clubAccess.isEmpty ||
          profile.clubAccess.contains(activity.clubId);
      if (!hasClubAccess) return false;

      if (!widget.isSubscribed) {
        if (onlyFavorites && !favoriteIds.contains(activity.id)) {
          return false;
        }
        if (club != null) {
          final cleanClub = (activity.clubName ?? '')
              .replaceAll('Centro Libanés - ', '')
              .trim();
          if (cleanClub.toLowerCase() != club.toLowerCase()) return false;
        }
        if (onlyToday) {
          final hasToday = activity.grupos.any((g) => g.equipos.any(
              (eq) => eq.horarios.any((h) => h.diaSemana == todayWeekday)));
          if (!hasToday) return false;
        }
        if (weekdays.isNotEmpty) {
          final hasDay = activity.grupos.any((g) => g.equipos.any((eq) =>
              eq.horarios.any((h) => weekdays.contains(h.diaSemana))));
          if (!hasDay) return false;
        }
        if (timeSlot != null && !_matchesTimeSlot(activity, timeSlot)) {
          return false;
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

  void _showFilterBottomSheet(
    BuildContext context,
    List<ActivityModel> activities,
    dynamic profile,
    Set<int> favoriteIds,
  ) {
    final clubs = activities
        .map((a) => a.clubName?.replaceAll('Centro Libanés - ', '').trim())
        .where((c) => c != null && c.isNotEmpty && c != 'Centro Libanés')
        .cast<String>()
        .toSet()
        .toList();
    if (clubs.isEmpty) {
      clubs.addAll(['Hermes', 'Glaciar']);
    }

    const dayOptions = <MapEntry<int, String>>[
      MapEntry(1, 'Lun'),
      MapEntry(2, 'Mar'),
      MapEntry(3, 'Mié'),
      MapEntry(4, 'Jue'),
      MapEntry(5, 'Vie'),
      MapEntry(6, 'Sáb'),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final cs = Theme.of(ctx).colorScheme;
            final cl = ctx.clColors;
            final tt = Theme.of(ctx).textTheme;

            final matchingCount = _applyFilters(
              activities,
              weekdays: _selectedWeekdays,
              timeSlot: _selectedTimeSlot,
              audience: _selectedAudience,
              club: _selectedClub,
              onlyToday: _onlyToday,
              onlyFavorites: _onlyFavorites,
              favoriteIds: favoriteIds,
              query: _searchQuery,
              profile: profile,
            ).length;

            return Container(
              padding: EdgeInsets.fromLTRB(
                ClTokens.space7,
                ClTokens.space4,
                ClTokens.space7,
                MediaQuery.of(ctx).viewInsets.bottom + ClTokens.space8,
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Filtros',
                            style:
                                tt.headlineSmall?.copyWith(color: cs.onSurface),
                          ),
                          GestureDetector(
                            onTap: () {
                              _resetFilters();
                              setSheetState(() {});
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 4,
                              ),
                              child: Text(
                                'Limpiar',
                                style:
                                    tt.labelMedium?.copyWith(color: cl.accent),
                              ),
                            ),
                          ),
                        ],
                      ),
                      // 1. DÍA (Flujo 3.2)
                      const SizedBox(height: ClTokens.space5),
                      Text(
                        'DÍA',
                        style: ctx.clType.eyebrow
                            .copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space3),
                      Wrap(
                        spacing: ClTokens.space3,
                        runSpacing: ClTokens.space2,
                        children: dayOptions.map((d) {
                          final selected = _selectedWeekdays.contains(d.key);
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
                      // 2. HORARIO (Flujo 3.2)
                      const SizedBox(height: ClTokens.space5),
                      Text(
                        'HORARIO',
                        style: ctx.clType.eyebrow
                            .copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space3),
                      Wrap(
                        spacing: ClTokens.space3,
                        runSpacing: ClTokens.space2,
                        children: ['Mañana', 'Tarde', 'Noche'].map((slot) {
                          final selected = _selectedTimeSlot == slot;
                          return ClFilterChip(
                            label: slot,
                            selected: selected,
                            onTap: () {
                              setState(() =>
                                  _selectedTimeSlot = selected ? null : slot);
                              setSheetState(() {});
                            },
                          );
                        }).toList(),
                      ),
                      // 3. PARA (Flujo 3.2)
                      const SizedBox(height: ClTokens.space5),
                      Text(
                        'PARA',
                        style: ctx.clType.eyebrow
                            .copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space3),
                      Wrap(
                        spacing: ClTokens.space3,
                        runSpacing: ClTokens.space2,
                        children:
                            ['Adultos', 'Niños', '60 y más'].map((audience) {
                          final selected = _selectedAudience == audience;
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
                      // 4. UNIDAD (Flujo 3.2)
                      const SizedBox(height: ClTokens.space5),
                      Text(
                        'UNIDAD',
                        style: ctx.clType.eyebrow
                            .copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space3),
                      Wrap(
                        spacing: ClTokens.space3,
                        runSpacing: ClTokens.space2,
                        children: clubs.map((club) {
                          final selected = _selectedClub == club;
                          return ClFilterChip(
                            label: club,
                            selected: selected,
                            onTap: () {
                              setState(
                                  () => _selectedClub = selected ? null : club);
                              setSheetState(() {});
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: ClTokens.space7),
                      SizedBox(
                        height: ClTokens.buttonHeight,
                        child: FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(
                            'Ver $matchingCount ${matchingCount == 1 ? "actividad" : "actividades"}',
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
  }

  String _buildSummaryMeta(int count) {
    final parts = <String>[
      '$count ${count == 1 ? "actividad" : "actividades"}',
    ];
    if (_onlyFavorites) parts.add('Favoritas');
    if (_onlyToday) parts.add('Hoy');
    if (_selectedAudience != null) parts.add(_selectedAudience!);
    if (_selectedTimeSlot != null) parts.add(_selectedTimeSlot!);
    if (_selectedClub != null) parts.add(_selectedClub!);
    return parts.join(' · ');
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

          final List<ActivityModel>? filteredList = asyncActivities.maybeWhen(
            data: (activities) => _applyFilters(
              activities,
              weekdays: _selectedWeekdays,
              timeSlot: _selectedTimeSlot,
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
                                hintText: 'Actividad, profesor o lugar',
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
                                    label: 'Todas',
                                    selected: !_hasAnyFilter,
                                    onTap: _resetFilters,
                                  ),
                                  const SizedBox(width: ClTokens.space3),
                                  ClFilterChip(
                                    label: 'Hoy',
                                    selected: _onlyToday,
                                    onTap: () => setState(
                                        () => _onlyToday = !_onlyToday),
                                  ),
                                  const SizedBox(width: ClTokens.space3),
                                  ClFilterChip(
                                    label: _sheetFilterCount > 0
                                        ? 'Filtros · $_sheetFilterCount'
                                        : 'Filtros',
                                    icon: Icons.tune_rounded,
                                    selected: _sheetFilterCount > 0,
                                    onTap: () => asyncActivities.whenData(
                                      (acts) => _showFilterBottomSheet(
                                        context,
                                        acts,
                                        profile,
                                        favoriteIds,
                                      ),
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
              ...asyncActivities.when<List<Widget>>(
                loading: () => [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ClTokens.marginCompact,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ClSkeletonBox(
                              width: 140, height: 14, radius: 6),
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
                ],
                error: (err, _) => [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ClTokens.marginCompact,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: ClBanner(
                        title: 'No pudimos cargar las actividades',
                        message: 'Revisa tu conexión e intenta de nuevo.',
                        variant: ClBannerVariant.error,
                        actionLabel: 'Intentar de nuevo',
                        onAction: () => ref.invalidate(activitiesProvider),
                      ),
                    ),
                  ),
                ],
                data: (_) {
                  final filtered = filteredList ?? const <ActivityModel>[];
                  if (filtered.isEmpty) {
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
                                  style: tt.titleSmall
                                      ?.copyWith(color: cs.onSurface),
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
                                    child: const Text(
                                        'Ver todas las actividades'),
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
                          padding:
                              const EdgeInsets.only(bottom: ClTokens.space4),
                          child: Text(
                            _buildSummaryMeta(filtered.length),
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
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          mainAxisSpacing: ClTokens.gutter,
                          crossAxisSpacing: ClTokens.gutter,
                          mainAxisExtent: tileHeight,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final activity = filtered[index];
                            final int? spots = activity.grupos.isEmpty
                                ? null
                                : activity.grupos.any((g) => !g.tieneCupo)
                                    ? null
                                    : activity.grupos.fold<int>(
                                        0,
                                        (int s, g) =>
                                            s + (g.cupoDisponible ?? 0),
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
                                if (!widget.isSubscribed &&
                                    hasEnrollPermission) {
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
                          childCount: filtered.length,
                        ),
                      ),
                    ),
                  ];
                },
              ),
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
