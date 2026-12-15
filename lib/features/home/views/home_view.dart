import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app_arzsuite/core/network/api_endpoints.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/utils/cl_formatters.dart';
import 'package:app_arzsuite/core/widgets/cl_backdrop.dart';
import 'package:app_arzsuite/core/widgets/cl_components.dart';
import 'package:app_arzsuite/core/widgets/responsive_container.dart';
import 'package:app_arzsuite/core/widgets/main_layout.dart';
import 'package:app_arzsuite/core/widgets/toast_alerts.dart';

import 'package:app_arzsuite/core/providers/auth_provider.dart';
import 'package:app_arzsuite/core/providers/api_client_notifier.dart';
import 'package:app_arzsuite/features/profile/providers/profile_provider.dart';
import 'package:app_arzsuite/features/profile/views/health_view.dart';
import 'package:app_arzsuite/features/activities/providers/family_agenda_provider.dart';
import 'package:app_arzsuite/features/activities/models/family_agenda_item.dart';
import 'package:app_arzsuite/features/activities/views/activities_dashboard_view.dart';
import 'package:app_arzsuite/features/events/providers/events_provider.dart';
import 'package:app_arzsuite/features/events/widgets/events_carousel.dart';

/// Recorrido 02 · Inicio (Pantallas 2.1 Primera vez, 2.2 Con clases, 2.3 Carnet digital, 2.4 Avisos)
/// + Recorrido 04 · Mis clases y detalle con hoja de confirmación (4.1 a 4.4).
class HomeView extends ConsumerWidget {
  const HomeView({super.key});

  String _formatHeaderDate(DateTime d) {
    const days = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    const months = [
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
    return '${days[(d.weekday - 1).clamp(0, 6)]} ${d.day} de ${months[(d.month - 1).clamp(0, 11)]}';
  }

  void _openCarnet(BuildContext context, WidgetRef ref) {
    final profile = ref.read(profileProvider).valueOrNull;
    final member = ref.read(authProvider);

    final rawName = profile?.fullname ?? member?.firstName ?? 'Socio';
    final cleanName = ClFormatters.memberName(rawName);
    final memberNum = profile?.entityid ?? member?.membershipNumber ?? '1045701';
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

  void _openAvisos(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const _AvisosScreen()),
    );
  }

  void _openMisClases(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MisClasesScreen()),
    );
  }

  void _openClassDetail(BuildContext context, FamilyAgendaItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _ClassDetailScreen(item: item)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentMember = ref.watch(authProvider);
    final profileAsync = ref.watch(profileProvider);
    final agendaAsync = ref.watch(familyAgendaProvider);
    final healthAsync = ref.watch(healthProvider);
    final eventsAsync = ref.watch(institutionalEventsProvider);

    String firstName = 'Socio';
    final rawName = profileAsync.valueOrNull?.fullname ?? currentMember?.firstName ?? '';
    if (rawName.isNotEmpty) {
      final cleaned = ClFormatters.memberName(rawName);
      firstName = cleaned.split(' ').first;
    }

    final greetingLine = 'Hola, $firstName · ${_formatHeaderDate(DateTime.now())}';

    // Próxima clase a partir del momento actual
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final upcomingItems = (agendaAsync.valueOrNull ?? [])
        .where((i) => i.timestamp >= nowSec - 3600)
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final nextClass = upcomingItems.isNotEmpty
        ? upcomingItems.first
        : ((agendaAsync.valueOrNull?.isNotEmpty == true)
            ? agendaAsync.valueOrNull!.first
            : null);

    return MainLayout(
      activeIndex: 0,
      useSafeAreaTop: false,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: ResponsiveContainer(
          padding: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Portada con foto (3.5) + Barra superior principal (3.3) ──
              Stack(
                children: [
                  if (nextClass != null)
                    ClHeroCover(
                      height: ClTokens.heroHeight,
                      image: ApiEndpoints.resolveMediaUrl(nextClass.bannerUrl) !=
                              null
                          ? NetworkImage(
                              ApiEndpoints.resolveMediaUrl(nextClass.bannerUrl)!,
                            )
                          : null,
                      greeting: greetingLine,
                      eyebrow:
                          'TU PRÓXIMA CLASE · ${ClFormatters.friendlyDate(DateTime.fromMillisecondsSinceEpoch(nextClass.timestamp * 1000)).toUpperCase()} ${_extractStartTime(nextClass.timeBlock)}',
                      title: _ClassListCard.cleanActivityDisplayTitle(
                        nextClass.title,
                      ),
                      subtitle: [
                        ClFormatters.location(
                          nextClass.lugarSeleccionado?.isNotEmpty == true
                              ? '${nextClass.subtitle.replaceAll(' - ', ', ')} · ${nextClass.lugarSeleccionado}'
                              : nextClass.subtitle.replaceAll(' - ', ', '),
                        ),
                        if (nextClass.profesorName?.trim().isNotEmpty == true)
                          ClFormatters.professorName(nextClass.profesorName),
                      ].join(' · '),
                      actions: [
                        ClHeroButton(
                          label: 'Ver detalle',
                          isPrimary: true,
                          onPressed: () => _openClassDetail(context, nextClass),
                        ),
                        ClHeroButton(
                          label: 'Mis clases',
                          isPrimary: false,
                          onPressed: () => _openMisClases(context),
                        ),
                      ],
                    )
                  else
                    ClHeroCover(
                      height: ClTokens.heroHeight,
                      greeting: greetingLine,
                      eyebrow: 'BIENVENIDO A TU CLUB',
                      title: 'Elige tu primera clase',
                      subtitle:
                          'Más de 120 actividades en Hermes y Glaciar. Muchas ya vienen con tu membresía.',
                      actions: [
                        ClHeroButton(
                          label: 'Ver actividades',
                          isPrimary: true,
                          onPressed: () {
                            Navigator.of(context).pushReplacement(
                              PageRouteBuilder(
                                pageBuilder: (_, __, ___) =>
                                    const ActivitiesDashboardView(),
                                transitionDuration: Duration.zero,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.only(top: ClTokens.space2),
                        child: ClMainTopBar(
                          onCarnetTap: () => _openCarnet(context, ref),
                          onAvisosTap: () => _openAvisos(context),
                          hasUnreadAvisos: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // ── Contenido que sube 24 px sobre el fundido (comp.hero.overlapNext) ──
              Transform.translate(
                offset: const Offset(0, -ClTokens.heroOverlapNext),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ClTokens.marginCompact,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Sección TU SALUD · Última consulta (Pantallas 2.1 y 2.2)
                      _buildHealthSummarySection(context, healthAsync),

                      const SizedBox(height: ClTokens.space8),

                      // 2. Sección MIS CLASES / AGENDA DE LA SEMANA
                      _buildUpcomingClassesSection(context, agendaAsync),

                      // 3. Eventos institucionales (si existen)
                      eventsAsync.when(
                        loading: () => const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: ClTokens.space8),
                            ClSkeletonBox(width: 90, height: 12, radius: 6),
                            SizedBox(height: 6),
                            ClSkeletonBox(width: 170, height: 24, radius: 8),
                            SizedBox(height: ClTokens.space4),
                            ClSkeletonBox(height: 180),
                          ],
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                        data: (events) {
                          if (events.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: ClTokens.space8),
                              Text(
                                'EN EL CLUB',
                                style: context.clType.eyebrow.copyWith(
                                  color: context.clColors.accent,
                                ),
                              ),
                              const SizedBox(height: ClTokens.space1),
                              Text(
                                'Próximos eventos',
                                style: Theme.of(context).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: ClTokens.space4),
                              const EventsCarousel(),
                            ],
                          );
                        },
                      ),

                      // Espacio libre obligatorio al final (sys.layout.bottomBarClearance = 112)
                      const SizedBox(height: ClTokens.bottomBarClearance),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _extractStartTime(String rawTime) {
    final match = RegExp(r'\d{1,2}:\d{2}').firstMatch(rawTime);
    return match?.group(0) ?? rawTime.split(' ').first;
  }

  Widget _buildHealthSummarySection(
    BuildContext context,
    AsyncValue<HealthData> healthAsync,
  ) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    void goToHealth() {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const MainLayout(
            activeIndex: 2,
            useSafeAreaTop: false,
            child: HealthView(),
          ),
          transitionDuration: Duration.zero,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TU SALUD',
                  style: context.clType.eyebrow.copyWith(color: cl.accent),
                ),
                const SizedBox(height: 2),
                Text(
                  'Última consulta',
                  style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                ),
              ],
            ),
            GestureDetector(
              onTap: goToHealth,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ver todo',
                      style: tt.labelMedium?.copyWith(color: cl.accent),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded, size: 18, color: cl.accent),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: ClTokens.space4),
        healthAsync.when(
          loading: () => const ClSkeletonCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClSkeletonBox(width: 170, height: 12, radius: 6),
                      SizedBox(height: 10),
                      ClSkeletonBox(width: 118, height: 28, radius: 8),
                    ],
                  ),
                ),
                ClSkeletonBox(width: 76, height: 24, radius: 8),
              ],
            ),
          ),
          error: (_, __) => ClCard(
            onTap: goToHealth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Servicio médico del club',
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Consulta tus signos vitales y visitas',
                        style: tt.titleSmall?.copyWith(color: cs.onSurface),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
          data: (health) {
            final bp = health.vitals?.tensionArterial;
            final lastRecord = health.medicalRecords.isNotEmpty
                ? health.medicalRecords.first
                : null;
            final rawDate = lastRecord?.visitDate ?? health.vitals?.date;
            String dateLabel = 'Servicio médico';
            if (rawDate != null && rawDate.trim().isNotEmpty) {
              final clean = rawDate.trim().split(' ').first;
              final parts = clean.split(RegExp(r'[-/]'));
              DateTime? dt;
              if (parts.length == 3) {
                dt = parts[0].length == 4
                    ? DateTime.tryParse(clean)
                    : DateTime(
                        int.tryParse(parts[2]) ?? DateTime.now().year,
                        int.tryParse(parts[1]) ?? 1,
                        int.tryParse(parts[0]) ?? 1,
                      );
              }
              dateLabel = dt != null ? ClFormatters.shortDate(dt) : clean;
            }
            final rawLoc = lastRecord?.locationName ?? health.vitals?.locationName;
            final locLabel = (rawLoc != null &&
                    rawLoc.trim().isNotEmpty &&
                    rawLoc.toLowerCase() != 'no especificada')
                ? 'Servicio médico ${ClFormatters.location(rawLoc)}'
                : 'Servicio médico';

            if (bp != null && bp.trim().isNotEmpty) {
              final bpParts = bp.trim().split('/');
              final sys = double.tryParse(bpParts.first.trim());
              final dia = bpParts.length > 1
                  ? double.tryParse(bpParts[1].trim())
                  : null;
              final inRange = sys != null &&
                  sys >= 90 &&
                  sys <= 130 &&
                  (dia == null || (dia >= 60 && dia <= 85));

              return ClCard(
                onTap: goToHealth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$dateLabel · $locLabel',
                            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                bp,
                                style: context.clType.dataLarge.copyWith(
                                  color: cs.onSurface,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'mmHg',
                                style: tt.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    ClStatusBadge(
                      label: inRange ? 'En rango' : 'Fuera de rango',
                      variant: inRange
                          ? ClBadgeVariant.success
                          : ClBadgeVariant.error,
                    ),
                  ],
                ),
              );
            }

            return ClCard(
              onTap: goToHealth,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tensión arterial',
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sin registro',
                          style: tt.titleSmall?.copyWith(color: cs.onSurface),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Se registra en tu próxima visita a servicio médico',
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildUpcomingClassesSection(
    BuildContext context,
    AsyncValue<List<FamilyAgendaItem>> agendaAsync,
  ) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TU SEMANA',
                  style: context.clType.eyebrow.copyWith(color: cl.accent),
                ),
                const SizedBox(height: 2),
                Text(
                  'Mis clases',
                  style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                ),
              ],
            ),
            GestureDetector(
              onTap: () => _openMisClases(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ver agenda',
                      style: tt.labelMedium?.copyWith(color: cl.accent),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded, size: 18, color: cl.accent),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: ClTokens.space4),
        agendaAsync.when(
          loading: () => const Column(
            children: [
              _ClassCardSkeleton(),
              SizedBox(height: ClTokens.space4),
              _ClassCardSkeleton(),
            ],
          ),
          error: (_, __) => const ClBanner(
            title: 'No pudimos cargar tus clases',
            message: 'Revisa tu conexión e intenta de nuevo.',
            variant: ClBannerVariant.error,
          ),
          data: (items) {
            if (items.isEmpty) {
              return ClCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aún no tienes clases esta semana',
                      style: tt.titleSmall?.copyWith(color: cs.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Explora el catálogo e inscríbete a las actividades incluidas en tu membresía.',
                      style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: ClTokens.space5),
                    SizedBox(
                      height: ClTokens.buttonHeightCompact,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).pushReplacement(
                            PageRouteBuilder(
                              pageBuilder: (_, __, ___) =>
                                  const ActivitiesDashboardView(),
                              transitionDuration: Duration.zero,
                            ),
                          );
                        },
                        child: const Text('Ver actividades'),
                      ),
                    ),
                  ],
                ),
              );
            }

            final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
            final upcomingOnly = items
                .where((i) => i.timestamp >= nowSec - 3600)
                .toList();
            final previewItems =
                (upcomingOnly.isNotEmpty ? upcomingOnly : items)
                    .take(3)
                    .toList();
            return Column(
              children: previewItems.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: ClTokens.space4),
                  child: _ClassListCard(
                    item: item,
                    onTap: () => _openClassDetail(context, item),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

/// Tarjeta de clase que se toca completa y lleva al detalle (Sección 3.6:
/// "Lo que deshace algo, como cancelar una clase, nunca va en la tarjeta. Va en el detalle").
class _ClassListCard extends StatelessWidget {
  final FamilyAgendaItem item;
  final VoidCallback onTap;
  final bool showPersonBadge;
  final bool isCurrentUser;

  const _ClassListCard({
    required this.item,
    required this.onTap,
    this.showPersonBadge = false,
    this.isCurrentUser = false,
  });

  static String cleanActivityDisplayTitle(String rawTitle) {
    final cleaned = rawTitle
        .replaceAll(
          RegExp(
            r'\s*[•·-]\s*(general|grupo único|grupo unico|único|unico|libre)\s*$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    return ClFormatters.activityName(cleaned);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final startTime = HomeView._extractStartTime(item.timeBlock);
    final durationClean = ClFormatters.duration(item.durationStr);
    final activityTitle = cleanActivityDisplayTitle(item.title);
    final rawSub = item.subtitle.replaceAll(' - ', ', ');
    final locationClean = ClFormatters.location(
      item.lugarSeleccionado?.isNotEmpty == true
          ? '$rawSub · ${item.lugarSeleccionado}'
          : rawSub,
    );
    final profClean = item.profesorName?.trim().isNotEmpty == true
        ? ClFormatters.professorName(item.profesorName)
        : null;
    final subtitleLine = profClean != null && profClean != 'Por asignar'
        ? '$profClean · $locationClean'
        : locationClean;

    final personClean = ClFormatters.memberName(item.personName);
    final personFirst = personClean.isNotEmpty
        ? personClean.split(' ').first
        : 'Socio';
    final personInitial =
        personFirst.isNotEmpty ? personFirst[0].toUpperCase() : 'S';
    final resolvedBanner = ApiEndpoints.resolveMediaUrl(item.bannerUrl);

    return ClCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Miniatura 68 × 68 con foto de la actividad + velo oscuro (Hood 4.1 / 4.2)
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF2B483D),
                  Color(0xFF193128),
                  Color(0xFF3E3400),
                ],
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (resolvedBanner != null)
                  Image.network(
                    resolvedBanner,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x4D000000),
                        Color(0xB30D1512),
                      ],
                    ),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      startTime,
                      style: context.clType.dataMedium.copyWith(
                        fontSize: 16,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                    if (durationClean.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        durationClean,
                        style: tt.labelSmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: ClTokens.space4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showPersonBadge && personClean.isNotEmpty) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: isCurrentUser
                              ? cs.primaryContainer
                              : cl.infoContainer,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          personInitial,
                          style: tt.labelSmall?.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isCurrentUser
                                ? cs.onPrimaryContainer
                                : cl.onInfoContainer,
                            height: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          isCurrentUser ? '$personFirst · tú' : personFirst,
                          style: tt.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  activityTitle,
                  style: tt.titleSmall?.copyWith(color: cs.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleLine,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!showPersonBadge) ...[
                  const SizedBox(height: 8),
                  const ClStatusBadge(
                    label: 'Inscrita',
                    variant: ClBadgeVariant.success,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: ClTokens.space2),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _ClassCardSkeleton extends StatelessWidget {
  const _ClassCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const ClSkeletonCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClSkeletonBox(
            width: 68,
            height: 68,
            radius: ClTokens.radiusMedium,
          ),
          SizedBox(width: ClTokens.space4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClSkeletonBox(width: 170, height: 15, radius: 7),
                SizedBox(height: 8),
                ClSkeletonBox(width: 130, height: 12, radius: 6),
                SizedBox(height: 10),
                ClSkeletonBox(width: 72, height: 22, radius: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 04 · RECORRIDO: MIS CLASES (Pantallas 4.1 y 4.2)
// =============================================================================

class MisClasesScreen extends ConsumerStatefulWidget {
  const MisClasesScreen({super.key});

  @override
  ConsumerState<MisClasesScreen> createState() => _MisClasesScreenState();
}

class _MisClasesScreenState extends ConsumerState<MisClasesScreen> {
  String _selectedMemberFilter = 'ME'; // 'ME', 'ALL', o socioId
  String _periodSegment = 'Próximas'; // 'Próximas' | 'Pasadas'
  late DateTime _selectedDay;
  bool _didInitialAutoSelectDay = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _formatDayEyebrow(DateTime d, DateTime today) {
    const weekdays = [
      'LUNES',
      'MARTES',
      'MIÉRCOLES',
      'JUEVES',
      'VIERNES',
      'SÁBADO',
      'DOMINGO',
    ];
    const months = [
      'ENERO',
      'FEBRERO',
      'MARZO',
      'ABRIL',
      'MAYO',
      'JUNIO',
      'JULIO',
      'AGOSTO',
      'SEPTIEMBRE',
      'OCTUBRE',
      'NOVIEMBRE',
      'DICIEMBRE',
    ];
    final wd = weekdays[(d.weekday - 1).clamp(0, 6)];
    final diff = d.difference(today).inDays;
    if (diff == 0) return 'HOY · $wd ${d.day}';
    if (diff == 1) return 'MAÑANA · $wd ${d.day}';
    if (diff == -1) return 'AYER · $wd ${d.day}';
    return '$wd ${d.day} DE ${months[(d.month - 1).clamp(0, 11)]}';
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

  void _syncSelectedDayToNearestClass(
    List<FamilyAgendaItem> items,
    List<DateTime> stripDays,
  ) {
    if (items.isEmpty) return;
    final hasOnCurrent = items.any((it) {
      final d = DateTime.fromMillisecondsSinceEpoch(it.timestamp * 1000);
      return _sameDay(d, _selectedDay);
    });
    if (hasOnCurrent) return;

    for (final day in stripDays) {
      final match = items.any((it) {
        final d = DateTime.fromMillisecondsSinceEpoch(it.timestamp * 1000);
        return _sameDay(d, day);
      });
      if (match) {
        setState(() => _selectedDay = day);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final currentMember = ref.watch(authProvider);
    final profile = ref.watch(profileProvider).valueOrNull;
    final agendaAsync = ref.watch(familyAgendaProvider);
    final myId = profile?.id.toString() ?? currentMember?.id ?? '';

    final now = DateTime.now();
    final nowSec = now.millisecondsSinceEpoch ~/ 1000;
    final today = DateTime(now.year, now.month, now.day);
    final List<DateTime> days = _periodSegment == 'Próximas'
        ? List.generate(14, (i) => today.add(Duration(days: i)))
        : List.generate(14, (i) => today.subtract(Duration(days: i)))
            .reversed
            .toList();

    return MainLayout(
      activeIndex: 1,
      child: agendaAsync.when(
        loading: () => ListView(
          padding: const EdgeInsets.fromLTRB(
            ClTokens.marginCompact,
            ClTokens.space2,
            ClTokens.marginCompact,
            ClTokens.bottomBarClearance,
          ),
          children: const [
            SizedBox(height: ClTokens.topAppBarMainHeight),
            SizedBox(height: ClTokens.space4),
            ClSkeletonBox(width: 150, height: 28, radius: 8),
            SizedBox(height: ClTokens.space4),
            Row(
              children: [
                ClSkeletonBox(width: 72, height: 40, radius: 999),
                SizedBox(width: ClTokens.space3),
                ClSkeletonBox(width: 126, height: 40, radius: 999),
              ],
            ),
            SizedBox(height: ClTokens.space4),
            ClSkeletonBox(height: 48, radius: 999),
            SizedBox(height: ClTokens.space4),
            ClSkeletonBox(height: 64, radius: 16),
            SizedBox(height: ClTokens.space5),
            _ClassCardSkeleton(),
            SizedBox(height: ClTokens.space4),
            _ClassCardSkeleton(),
          ],
        ),
        error: (_, __) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: ClTokens.space2),
            ClMainTopBar(onCarnetTap: () => _openCarnet(context)),
            const Padding(
              padding: EdgeInsets.all(ClTokens.marginCompact),
              child: ClBanner(
                title: 'No pudimos cargar tu agenda',
                message: 'Revisa tu conexión e intenta más tarde.',
                variant: ClBannerVariant.error,
              ),
            ),
          ],
        ),
        data: (items) {
          final Map<String, String> familyMap = {};
          for (final it in items) {
            if (it.socioId.isNotEmpty && it.personName.isNotEmpty) {
              familyMap[it.socioId] = ClFormatters.memberName(it.personName);
            }
          }

          // 1. Filtrar por integrante ("Mías", "Toda la familia", o familiar)
          List<FamilyAgendaItem> memberFiltered = items;
          if (_selectedMemberFilter == 'ME' && myId.isNotEmpty) {
            final mine = items.where((i) => i.socioId == myId).toList();
            if (mine.isNotEmpty || familyMap.containsKey(myId)) {
              memberFiltered = mine;
            }
          } else if (_selectedMemberFilter != 'ALL' &&
              _selectedMemberFilter != 'ME') {
            memberFiltered = items
                .where((i) => i.socioId == _selectedMemberFilter)
                .toList();
          }

          // 2. Filtrar por periodo ("Próximas" vs "Pasadas")
          final List<FamilyAgendaItem> periodFiltered =
              _periodSegment == 'Próximas'
                  ? memberFiltered
                      .where((i) => i.timestamp >= nowSec - 3600)
                      .toList()
                  : memberFiltered
                      .where((i) => i.timestamp < nowSec - 3600)
                      .toList();

          // Auto-seleccionar el primer día con clase al abrir por primera vez
          if (!_didInitialAutoSelectDay && periodFiltered.isNotEmpty) {
            _didInitialAutoSelectDay = true;
            final hasToday = periodFiltered.any((it) {
              final d = DateTime.fromMillisecondsSinceEpoch(it.timestamp * 1000);
              return _sameDay(d, _selectedDay);
            });
            if (!hasToday) {
              for (final d in days) {
                final match = periodFiltered.any((it) {
                  final itDate =
                      DateTime.fromMillisecondsSinceEpoch(it.timestamp * 1000);
                  return _sameDay(itDate, d);
                });
                if (match) {
                  _selectedDay = d;
                  break;
                }
              }
            }
          }

          // 3. Días con puntito indicador en el ClDayPicker
          final Set<String> daysWithClass = {};
          for (final it in periodFiltered) {
            final d = DateTime.fromMillisecondsSinceEpoch(it.timestamp * 1000);
            daysWithClass.add(_dayKey(d));
          }

          // 4. Filtrar estrictamente por el día seleccionado y eliminar duplicados exactos
          final Set<String> seenKeys = {};
          final List<FamilyAgendaItem> dayClasses = [];
          for (final it in periodFiltered) {
            final d = DateTime.fromMillisecondsSinceEpoch(it.timestamp * 1000);
            if (_sameDay(d, _selectedDay)) {
              final dedupKey =
                  '${it.id}-${it.socioId}-${it.timestamp}-${it.title}';
              if (seenKeys.add(dedupKey)) {
                dayClasses.add(it);
              }
            }
          }
          dayClasses.sort((a, b) => a.timestamp.compareTo(b.timestamp));

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ResponsiveContainer(
              padding: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: ClTokens.space2),
                  // Barra superior principal con placa del logo y QR (Hood 4.1 / 4.2)
                  ClMainTopBar(
                    onCarnetTap: () => _openCarnet(context),
                    extraActions: Navigator.of(context).canPop()
                        ? [
                            ClIconButton(
                              icon: Icons.arrow_back_rounded,
                              semanticLabel: 'Regresar',
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                            const SizedBox(width: ClTokens.space2),
                          ]
                        : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      ClTokens.marginCompact,
                      ClTokens.space4,
                      ClTokens.marginCompact,
                      ClTokens.bottomBarClearance,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Mis clases',
                          style: tt.headlineLarge?.copyWith(color: cs.onSurface),
                        ),
                        const SizedBox(height: ClTokens.space4),
                        // Filtros por persona ("Mías", "Toda la familia", familiares)
                        if ((profile?.isTitular ?? false) ||
                            (currentMember?.isTitular ?? false) ||
                            (currentMember?.hasPermission('dashboard.agenda.view_all') ?? false) ||
                            (currentMember?.hasPermission('manage_family') ?? false) ||
                            familyMap.keys.any((k) => k != myId)) ...[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ClFilterChip(
                                  label: 'Mías',
                                  selected: _selectedMemberFilter == 'ME',
                                  onTap: () {
                                    setState(() => _selectedMemberFilter = 'ME');
                                    final nextList = myId.isNotEmpty
                                        ? items
                                            .where((i) => i.socioId == myId)
                                            .toList()
                                        : items;
                                    _syncSelectedDayToNearestClass(nextList, days);
                                  },
                                ),
                                const SizedBox(width: ClTokens.space3),
                                ClFilterChip(
                                  label: 'Toda la familia',
                                  selected: _selectedMemberFilter == 'ALL',
                                  onTap: () {
                                    setState(() => _selectedMemberFilter = 'ALL');
                                    _syncSelectedDayToNearestClass(items, days);
                                  },
                                ),
                                ...familyMap.entries
                                    .where((e) => e.key != myId)
                                    .map((entry) {
                                  final first = entry.value.split(' ').first;
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                      left: ClTokens.space3,
                                    ),
                                    child: ClFilterChip(
                                      label: first,
                                      selected:
                                          _selectedMemberFilter == entry.key,
                                      onTap: () {
                                        setState(
                                          () => _selectedMemberFilter = entry.key,
                                        );
                                        final famItems = items
                                            .where((i) => i.socioId == entry.key)
                                            .toList();
                                        _syncSelectedDayToNearestClass(
                                          famItems,
                                          days,
                                        );
                                      },
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const SizedBox(height: ClTokens.space4),
                        ],
                        // Selector segmentado ("Próximas" / "Pasadas")
                        ClSegmentedControl<String>(
                          values: const ['Próximas', 'Pasadas'],
                          selected: _periodSegment,
                          labelBuilder: (s) => s,
                          onChanged: (val) {
                            setState(() {
                              _periodSegment = val;
                              _selectedDay = today;
                            });
                            final nextDays = val == 'Próximas'
                                ? List.generate(
                                    14,
                                    (i) => today.add(Duration(days: i)),
                                  )
                                : List.generate(
                                    14,
                                    (i) => today.subtract(Duration(days: i)),
                                  );
                            final segItems = val == 'Próximas'
                                ? memberFiltered
                                    .where((i) => i.timestamp >= nowSec - 3600)
                                    .toList()
                                : memberFiltered
                                    .where((i) => i.timestamp < nowSec - 3600)
                                    .toList();
                            _syncSelectedDayToNearestClass(segItems, nextDays);
                          },
                        ),
                        const SizedBox(height: ClTokens.space5),
                        // Selector de días (3.8)
                        ClDayPicker(
                          days: days,
                          selectedDay: _selectedDay,
                          daysWithClasses: daysWithClass,
                          onDaySelected: (d) => setState(() => _selectedDay = d),
                        ),
                        const SizedBox(height: ClTokens.space6),
                        Text(
                          _formatDayEyebrow(_selectedDay, today),
                          style: context.clType.eyebrow.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: ClTokens.space4),
                        if (dayClasses.isEmpty)
                          ClCard(
                            padding: const EdgeInsets.all(ClTokens.space6),
                            child: Column(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: context.clColors.accentContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.event_available_outlined,
                                    color: context.clColors.accent,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(height: ClTokens.space4),
                                Text(
                                  _periodSegment == 'Pasadas'
                                      ? 'Sin clases registradas en este día'
                                      : 'No tienes clases este día',
                                  textAlign: TextAlign.center,
                                  style: tt.titleSmall?.copyWith(
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  daysWithClass.isNotEmpty
                                      ? 'Toca uno de los días marcados con punto para ver tus sesiones programadas.'
                                      : 'Hay actividades con lugares disponibles en Hermes y Glaciar.',
                                  textAlign: TextAlign.center,
                                  style: tt.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                if (_periodSegment == 'Próximas' &&
                                    daysWithClass.isEmpty) ...[
                                  const SizedBox(height: ClTokens.space5),
                                  SizedBox(
                                    height: ClTokens.buttonHeightCompact,
                                    child: OutlinedButton(
                                      onPressed: () {
                                        Navigator.of(context).pushReplacement(
                                          PageRouteBuilder(
                                            pageBuilder: (_, __, ___) =>
                                                const ActivitiesDashboardView(),
                                            transitionDuration: Duration.zero,
                                          ),
                                        );
                                      },
                                      child: const Text('Ver actividades'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          ...dayClasses.map((item) {
                            return Padding(
                              padding:
                                  const EdgeInsets.only(bottom: ClTokens.space4),
                              child: _ClassListCard(
                                item: item,
                                showPersonBadge: _selectedMemberFilter != 'ME',
                                isCurrentUser:
                                    myId.isNotEmpty && item.socioId == myId,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          _ClassDetailScreen(item: item),
                                    ),
                                  );
                                },
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// 4.3 DETALLE DE CLASE Y 4.4 HOJA INFERIOR DE CONFIRMACIÓN PARA CANCELAR
// =============================================================================

class _ClassDetailScreen extends ConsumerStatefulWidget {
  final FamilyAgendaItem item;

  const _ClassDetailScreen({required this.item});

  @override
  ConsumerState<_ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends ConsumerState<_ClassDetailScreen> {
  bool _isCancelling = false;

  Future<void> _confirmAndCancel(bool isMine) async {
    final item = widget.item;
    final cleanTitle = _ClassListCard.cleanActivityDisplayTitle(item.title);
    final startTime = HomeView._extractStartTime(item.timeBlock);
    final personFirst = ClFormatters.memberName(item.personName).split(' ').first;
    final eventDate = DateTime.fromMillisecondsSinceEpoch(item.timestamp * 1000);
    final dayLabel = ClFormatters.friendlyDate(eventDate).toLowerCase();

    final confirmed = await showClConfirmBottomSheet(
      context: context,
      title: isMine
          ? '¿Cancelar tu lugar de $dayLabel?'
          : '¿Cancelar el lugar de $personFirst de $dayLabel?',
      description: isMine
          ? '$cleanTitle, $dayLabel a las $startTime. Tu lugar quedará libre para otro socio. Tu inscripción al grupo sigue activa.'
          : '$cleanTitle, $dayLabel a las $startTime. Su lugar quedará libre para otro socio. Su inscripción al grupo sigue activa.',
      safeButtonLabel: isMine ? 'Mantener mi lugar' : 'Mantener su lugar',
      destructiveButtonLabel: 'Sí, cancelar',
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      final apiClient = ref.read(apiClientNotifierProvider);
      final res = await apiClient.dio.post(
        'arzsuite/actividades/cancelar-inscripcion',
        data: {'inscripcion_id': item.id},
      );
      if (res.data['success'] == true) {
        ref.invalidate(familyAgendaProvider);
        if (mounted) {
          ToastAlerts.showSuccess(
            context,
            'Lugar de $personFirst cancelado',
          );
          Navigator.of(context).pop();
        }
      }
    } on DioException catch (e) {
      if (mounted) {
        final msg = e.response?.data is Map && e.response?.data['message'] != null
            ? e.response!.data['message'].toString()
            : 'No pudimos cancelar tu lugar. Revisa tu conexión.';
        ToastAlerts.showError(context, msg);
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  Future<void> _openMaps() async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=Centro+Libanes+CDMX',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _addToCalendar(
    String cleanTitle,
    String cleanLocation,
    DateTime startDate,
  ) async {
    final endDate = startDate.add(const Duration(hours: 1));
    String fmt(DateTime d) {
      final u = d.toUtc();
      return '${u.year.toString().padLeft(4, '0')}'
          '${u.month.toString().padLeft(2, '0')}'
          '${u.day.toString().padLeft(2, '0')}T'
          '${u.hour.toString().padLeft(2, '0')}'
          '${u.minute.toString().padLeft(2, '0')}00Z';
    }

    final uri = Uri.https(
      'calendar.google.com',
      '/calendar/render',
      {
        'action': 'TEMPLATE',
        'text': '$cleanTitle · Centro Libanés',
        'dates': '${fmt(startDate)}/${fmt(endDate)}',
        'location': cleanLocation,
        'details': 'Clase reservada desde la app de Centro Libanés.',
      },
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static String _practicalBringHint(String cleanTitle) {
    final lower = cleanTitle.toLowerCase();
    if (lower.contains('natación') ||
        lower.contains('natacion') ||
        lower.contains('aqua') ||
        lower.contains('nado')) {
      return 'Traje de baño, gorra y goggles.';
    }
    if (lower.contains('danza') ||
        lower.contains('baile') ||
        lower.contains('árabe')) {
      return 'Ropa cómoda y calzado adecuado para salón.';
    }
    if (lower.contains('pilates') || lower.contains('yoga')) {
      return 'Ropa cómoda, calcetines antiderrapantes e hidratación.';
    }
    if (lower.contains('tenis') || lower.contains('pádel')) {
      return 'Raqueta o pala, tenis de cancha e hidratación.';
    }
    return 'Ropa deportiva cómoda, toalla e hidratación.';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final item = widget.item;
    final currentMember = ref.watch(authProvider);
    final profile = ref.watch(profileProvider).valueOrNull;
    final myId = profile?.id.toString() ?? currentMember?.id ?? '';
    final isMine = myId.isEmpty || item.socioId == myId;

    final cleanTitle = _ClassListCard.cleanActivityDisplayTitle(item.title);
    final eventDate = DateTime.fromMillisecondsSinceEpoch(item.timestamp * 1000);
    final dateStr = ClFormatters.friendlyDate(eventDate);
    final timeStr = item.timeRange?.isNotEmpty == true
        ? item.timeRange!
        : HomeView._extractStartTime(item.timeBlock);
    final rawSub = item.subtitle.replaceAll(' - ', ', ');
    final cleanLocation = ClFormatters.location(
      item.lugarSeleccionado?.isNotEmpty == true
          ? '$rawSub · ${item.lugarSeleccionado}'
          : rawSub,
    );
    final personFull = ClFormatters.memberName(item.personName);
    final personFirst = personFull.isNotEmpty ? personFull.split(' ').first : 'socio';
    final profClean = item.profesorName?.trim().isNotEmpty == true
        ? ClFormatters.professorName(item.profesorName)
        : null;

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    ClHeroCover(
                      height: ClTokens.heroDetailHeight,
                      image: ApiEndpoints.resolveMediaUrl(item.bannerUrl) != null
                          ? NetworkImage(
                              ApiEndpoints.resolveMediaUrl(item.bannerUrl)!,
                            )
                          : null,
                      topBadge: const ClStatusBadge(
                        label: 'Inscrita',
                        variant: ClBadgeVariant.success,
                      ),
                      title: cleanTitle,
                      subtitle: '$dateStr · $timeStr',
                    ),
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ClDetailTopBar(
                        title: '',
                        overPhoto: true,
                      ),
                    ),
                  ],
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
                              ClListItem(
                                icon: Icons.location_on_outlined,
                                overline: 'Dónde',
                                title: cleanLocation,
                                actionLabel: 'Cómo llegar',
                                onTap: _openMaps,
                              ),
                              if (profClean != null &&
                                  profClean != 'Por asignar') ...[
                                Divider(color: cs.outlineVariant, height: 1),
                                ClListItem(
                                  icon: Icons.person_outline_rounded,
                                  overline: 'Profesor',
                                  title: profClean,
                                ),
                              ],
                              Divider(color: cs.outlineVariant, height: 1),
                              ClListItem(
                                icon: Icons.schedule_rounded,
                                overline: 'Duración',
                                title: ClFormatters.duration(item.durationStr),
                              ),
                              if (personFull.isNotEmpty) ...[
                                Divider(color: cs.outlineVariant, height: 1),
                                ClListItem(
                                  icon: Icons.people_outline_rounded,
                                  overline: 'Para',
                                  title: personFull,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: ClTokens.space4),
                        ClBanner(
                          title: 'Qué llevar',
                          message: _practicalBringHint(cleanTitle),
                          variant: ClBannerVariant.practical,
                        ),
                        const SizedBox(height: ClTokens.space5),
                        SizedBox(
                          height: ClTokens.buttonHeight,
                          child: OutlinedButton(
                            onPressed: () => _addToCalendar(
                              cleanTitle,
                              cleanLocation,
                              eventDate,
                            ),
                            child: const Text('Agregar a mi calendario'),
                          ),
                        ),
                        const SizedBox(height: ClTokens.space3),
                        if (!item.isMatch) ...[
                          Center(
                            child: TextButton(
                              onPressed: _isCancelling
                                  ? null
                                  : () => _confirmAndCancel(isMine),
                              child: Text(
                                _isCancelling
                                    ? 'Cancelando...'
                                    : (isMine
                                        ? 'Cancelar mi lugar de hoy'
                                        : 'Cancelar el lugar de $personFirst'),
                                style: tt.labelLarge?.copyWith(color: cs.error),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: ClTokens.space8),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 2.4 AVISOS
// =============================================================================

class _AvisosScreen extends StatelessWidget {
  const _AvisosScreen();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const ClDetailTopBar(title: 'Avisos'),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              ClTokens.marginCompact,
              ClTokens.space4,
              ClTokens.marginCompact,
              ClTokens.space8,
            ),
            children: [
              Text(
                'HOY',
                style: context.clType.eyebrow.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: ClTokens.space3),
              ClCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    const ClListItem(
                      icon: Icons.monitor_heart_outlined,
                      title: 'Tus resultados ya están disponibles',
                      subtitle: 'Servicio médico del club · Reciente',
                    ),
                    Divider(color: cs.outlineVariant, height: 1),
                    const ClListItem(
                      icon: Icons.calendar_today_outlined,
                      title: 'Recordatorio de actividades',
                      subtitle: 'Revisa tus horarios confirmados de esta semana',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
