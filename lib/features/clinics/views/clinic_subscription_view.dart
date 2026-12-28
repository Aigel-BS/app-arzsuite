import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:app_arzsuite/core/network/api_endpoints.dart';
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
import 'package:app_arzsuite/features/activities/models/family_agenda_item.dart';
import 'package:app_arzsuite/features/activities/providers/family_agenda_provider.dart';
import 'package:app_arzsuite/features/clinics/models/clinic_model.dart';
import 'package:app_arzsuite/features/clinics/providers/clinics_provider.dart';
import 'package:app_arzsuite/features/clinics/widgets/clinic_qr_pass_sheet.dart';
import 'package:app_arzsuite/features/home/views/home_view.dart';
import 'package:app_arzsuite/features/profile/providers/profile_provider.dart';

/// Vista de Detalle e Inscripción de Clínica Deportiva (100% aislada de `ActivitySubscriptionView`).
class ClinicSubscriptionView extends ConsumerWidget {
  final ClinicModel clinic;

  const ClinicSubscriptionView({
    super.key,
    required this.clinic,
  });

  static String formatCycleDateRange(String startStr, String endStr) {
    final s = DateTime.tryParse(startStr);
    final e = DateTime.tryParse(endStr);
    if (s == null || e == null) {
      return '$startStr al $endStr';
    }
    return '${ClFormatters.shortDate(s)} al ${ClFormatters.shortDate(e)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final favIds = ref.watch(favoriteClinicIdsProvider);
    final isFav = favIds.contains(clinic.id);

    final liveClinics = ref.watch(clinicsProvider).valueOrNull;
    final activeClinic =
        liveClinics?.where((c) => c.id == clinic.id).firstOrNull ?? clinic;

    final agendaItems = ref.watch(familyAgendaProvider).valueOrNull ?? const [];
    final Map<int, FamilyAgendaItem> activePassesByEnrollment = {};
    for (final it in agendaItems) {
      if (it.isClinic &&
          it.clinicId == activeClinic.id &&
          it.qrToken != null &&
          it.qrToken!.isNotEmpty) {
        activePassesByEnrollment.putIfAbsent(it.id, () => it);
      }
    }
    final activePasses = activePassesByEnrollment.values.toList();

    final cleanTitle = ClFormatters.activityName(activeClinic.name);
    final resolvedBanner = ApiEndpoints.resolveMediaUrl(activeClinic.bannerUrl);
    final profClean = activeClinic.instructorName?.trim().isNotEmpty == true
        ? ClFormatters.professorName(activeClinic.instructorName)
        : 'Por asignar';
    final whereTitle = activeClinic.areaName?.trim().isNotEmpty == true
        ? '${activeClinic.clubName}, ${activeClinic.areaName!.trim()}'
        : activeClinic.clubName;
    final periodRange =
        formatCycleDateRange(activeClinic.startDate, activeClinic.endDate);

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
                                  eyebrow:
                                      'CLÍNICA DEPORTIVA · CICLO ${activeClinic.currentCycle}',
                                  topBadge: activePasses.isNotEmpty
                                      ? const ClStatusBadge(
                                          label: 'Inscrita · Pase QR activo',
                                          variant: ClBadgeVariant.success,
                                          icon: Icons.qr_code_2_rounded,
                                        )
                                      : null,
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
                                            .read(favoriteClinicIdsProvider
                                                .notifier)
                                            .toggle(activeClinic.id),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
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
                                        overline: 'Dónde',
                                        title: whereTitle,
                                        subtitle: activeClinic
                                                .hasActiveSubstitution
                                            ? 'Ubicación / suplencia vigente aplicada'
                                            : activeClinic.venueDetails,
                                      ),
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.person_outline_rounded,
                                        overline: 'Profesor titular',
                                        title: profClean,
                                      ),
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.schedule_rounded,
                                        overline: 'Días y horario',
                                        title:
                                            '${activeClinic.daysOfWeek} · ${activeClinic.timeRange}',
                                        subtitle:
                                            'Duración: ${activeClinic.durationStr} por sesión',
                                      ),
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.date_range_outlined,
                                        overline: 'Periodo vigente',
                                        title:
                                            'Ciclo ${activeClinic.currentCycle} · $periodRange',
                                        trailing: ClStatusBadge(
                                          label:
                                              activeClinic.status == 'ongoing'
                                                  ? 'En curso'
                                                  : 'Próxima',
                                          variant:
                                              activeClinic.status == 'ongoing'
                                                  ? ClBadgeVariant.success
                                                  : ClBadgeVariant.info,
                                        ),
                                      ),
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.groups_outlined,
                                        overline: 'Disponibilidad del ciclo',
                                        title: activeClinic.isFull
                                            ? 'Cupo lleno (${activeClinic.maxCapacity} lugares)'
                                            : '${activeClinic.cupoDisponible} de ${activeClinic.maxCapacity} lugares disponibles',
                                        trailing: ClStatusBadge(
                                          label: activeClinic.isFull
                                              ? 'Lleno'
                                              : (activeClinic.cupoDisponible <=
                                                      4
                                                  ? '${activeClinic.cupoDisponible} lugares'
                                                  : 'Con lugares'),
                                          variant: activeClinic.isFull
                                              ? ClBadgeVariant.error
                                              : (activeClinic.cupoDisponible <=
                                                      4
                                                  ? ClBadgeVariant.warning
                                                  : ClBadgeVariant.success),
                                        ),
                                      ),
                                      Divider(
                                          color: cs.outlineVariant, height: 1),
                                      ClListItem(
                                        icon: Icons.payments_outlined,
                                        overline: 'Inversión del ciclo',
                                        title: activeClinic.tieneCosto
                                            ? '\$${activeClinic.price.toStringAsFixed(0)} MXN por persona'
                                            : 'Sin costo',
                                        subtitle:
                                            'Incluye todas las clases del Ciclo ${activeClinic.currentCycle} y Pase QR de acceso a cancha',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                ClTokens.marginCompact,
                                0,
                                ClTokens.marginCompact,
                                ClTokens.space7,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (activePasses.isNotEmpty) ...[
                                    Text(
                                      activePasses.length == 1
                                          ? 'Tu pase QR de acceso'
                                          : 'Pases QR activos (${activePasses.length})',
                                      style: tt.titleMedium
                                          ?.copyWith(color: cs.onSurface),
                                    ),
                                    const SizedBox(height: ClTokens.space3),
                                    ClCard(
                                      padding: EdgeInsets.zero,
                                      child: Column(
                                        children: [
                                          for (int pIdx = 0;
                                              pIdx < activePasses.length;
                                              pIdx++) ...[
                                            if (pIdx > 0)
                                              Divider(
                                                color: cs.outlineVariant,
                                                height: 1,
                                              ),
                                            Builder(builder: (ctx) {
                                              final passItem =
                                                  activePasses[pIdx];
                                              final studentClean =
                                                  ClFormatters.memberName(
                                                passItem.personName,
                                              );
                                              return ClListItem(
                                                icon: Icons.qr_code_2_rounded,
                                                overline:
                                                    'CICLO ${passItem.cycleNumber ?? activeClinic.currentCycle} · ACCESO A CANCHA',
                                                title: studentClean.isNotEmpty
                                                    ? studentClean
                                                    : 'Socio inscrito',
                                                subtitle: passItem
                                                        .periodLabel ??
                                                    '${activeClinic.daysOfWeek} · ${activeClinic.timeRange}',
                                                actionLabel: 'Ver pase QR',
                                                onTap: () =>
                                                    showClinicQrPassSheet(
                                                  context: context,
                                                  clinicName: cleanTitle,
                                                  cycleNumber: passItem
                                                          .cycleNumber ??
                                                      activeClinic.currentCycle,
                                                  qrToken: passItem.qrToken!,
                                                  studentName:
                                                      studentClean.isNotEmpty
                                                          ? studentClean
                                                          : 'Socio',
                                                  scheduleSummary:
                                                      '${activeClinic.daysOfWeek} · ${activeClinic.timeRange}',
                                                  locationSummary: whereTitle,
                                                  periodLabel: passItem
                                                          .periodLabel ??
                                                      'Ciclo ${activeClinic.currentCycle} · $periodRange',
                                                  attendancesCount:
                                                      passItem.attendancesCount,
                                                ),
                                              );
                                            }),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: ClTokens.space5),
                                  ],
                                  if (activeClinic.description != null &&
                                      activeClinic.description!
                                          .trim()
                                          .isNotEmpty) ...[
                                    Text(
                                      'Acerca de la clínica',
                                      style: tt.titleMedium
                                          ?.copyWith(color: cs.onSurface),
                                    ),
                                    const SizedBox(height: ClTokens.space3),
                                    ClCard(
                                      child: Text(
                                        activeClinic.description!.trim(),
                                        style: tt.bodyMedium?.copyWith(
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: ClTokens.space5),
                                  ],
                                  ClBanner(
                                    title:
                                        'Pase QR individual de acceso a cancha',
                                    message:
                                        'Al confirmar tu inscripción al Ciclo ${activeClinic.currentCycle}, tu Pase QR quedará disponible en Mis clases para que el profesor registre tu asistencia en cada sesión.',
                                    variant: ClBannerVariant.practical,
                                    icon: Icons.qr_code_2_rounded,
                                  ),
                                ],
                              ),
                            ),
                          ],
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
                  color: cs.surface.withValues(alpha: 0.95),
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                child: ResponsiveContainer(
                  padding: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (activePasses.isNotEmpty) ...[
                        SizedBox(
                          height: ClTokens.buttonHeight,
                          child: FilledButton.icon(
                            onPressed: () {
                              final p = activePasses.first;
                              showClinicQrPassSheet(
                                context: context,
                                clinicName: cleanTitle,
                                cycleNumber:
                                    p.cycleNumber ?? activeClinic.currentCycle,
                                qrToken: p.qrToken!,
                                studentName:
                                    ClFormatters.memberName(p.personName),
                                scheduleSummary:
                                    '${activeClinic.daysOfWeek} · ${activeClinic.timeRange}',
                                locationSummary: whereTitle,
                                periodLabel: p.periodLabel ??
                                    'Ciclo ${activeClinic.currentCycle} · $periodRange',
                                attendancesCount: p.attendancesCount,
                              );
                            },
                            icon: const Icon(Icons.qr_code_2_rounded),
                            label: const Text('Ver mi pase QR de acceso'),
                          ),
                        ),
                        const SizedBox(height: ClTokens.space2),
                        SizedBox(
                          height: ClTokens.buttonHeightCompact,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => _ClinicEnrollmentWizard(
                                    clinic: activeClinic,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Inscribir a otro integrante'),
                          ),
                        ),
                      ] else
                        SizedBox(
                          height: ClTokens.buttonHeight,
                          child: FilledButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => _ClinicEnrollmentWizard(
                                    clinic: activeClinic,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              activeClinic.isFull
                                  ? 'Inscribirme con cupón de sobrecupo'
                                  : 'Inscribirme al Ciclo ${activeClinic.currentCycle}',
                            ),
                          ),
                        ),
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

class _ClinicBeneficiaryEntry {
  final int id;
  final int entityId;
  final String entityIdStr;
  final String rawName;
  final String cleanName;
  final String roleLabel;
  final int? age;
  final bool isTitular;
  final List<int> clubAccess;

  const _ClinicBeneficiaryEntry({
    required this.id,
    required this.entityId,
    required this.entityIdStr,
    required this.rawName,
    required this.cleanName,
    required this.roleLabel,
    required this.age,
    required this.isTitular,
    required this.clubAccess,
  });
}

enum _ClinicWizardStage {
  beneficiary,
  reviewPay,
}

class _ClinicEnrollmentWizard extends ConsumerStatefulWidget {
  final ClinicModel clinic;

  const _ClinicEnrollmentWizard({
    required this.clinic,
  });

  @override
  ConsumerState<_ClinicEnrollmentWizard> createState() =>
      _ClinicEnrollmentWizardState();
}

class _ClinicEnrollmentWizardState
    extends ConsumerState<_ClinicEnrollmentWizard> {
  int _stageIndex = 0;
  final List<int> _selectedBeneficiaryIds = [];
  bool _beneficiariesInitialized = false;

  // Cupón opcional CUP-XXXXXX-QR
  bool _couponSectionOpen = false;
  final TextEditingController _couponCtrl = TextEditingController();
  bool _isValidatingCoupon = false;
  ClinicCouponValidation? _appliedCoupon;

  // Términos y condiciones
  TermsStatus? _termsStatus;
  bool _termsAccepted = true;

  // Pago KarloPay / Solicitud al titular
  String _paymentMethod = 'card_new'; // 'card_saved' | 'card_new' | 'titular_request'
  String? _selectedSavedCardId;
  String _cardType = 'credit';
  bool _saveNewCardForFuture = false;
  bool _walletPhoneSyncedFromProfile = false;
  bool _didAutoSyncSavedCards = false;
  bool _isSubmitting = false;

  final TextEditingController _cardNumberCtrl = TextEditingController();
  final TextEditingController _cardHolderCtrl = TextEditingController();
  final TextEditingController _expMonthCtrl = TextEditingController();
  final TextEditingController _expYearCtrl = TextEditingController();
  final TextEditingController _cvvCtrl = TextEditingController();
  final TextEditingController _savedCardCvvCtrl = TextEditingController();
  TextEditingController? _walletPhoneCtrlRef;
  final TextEditingController _walletOtpCtrl = TextEditingController();

  // Resultado exitoso
  bool _enrollmentCompleted = false;
  bool _completedPendingTitular = false;
  List<ClinicEnrolledPass> _completedPasses = const [];

  TextEditingController get _walletPhoneCtrl {
    if (_walletPhoneCtrlRef == null) {
      final initial = ref.read(karloPayWalletProvider).phoneNumber;
      _walletPhoneCtrlRef = TextEditingController(text: initial);
    }
    return _walletPhoneCtrlRef!;
  }

  @override
  void initState() {
    super.initState();
    _couponSectionOpen = widget.clinic.isFull;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTerms();
      if (!mounted) return;
      final canPay = _canPayDirectly();
      final wallet = ref.read(karloPayWalletProvider);
      final cards = ref.read(karloPayCardsProvider).valueOrNull ?? const [];
      setState(() {
        if (widget.clinic.tieneCosto && !canPay) {
          _paymentMethod = 'titular_request';
        } else if (wallet.isSessionValid && cards.isNotEmpty) {
          _paymentMethod = 'card_saved';
        } else {
          _paymentMethod = 'card_new';
        }
      });
    });
  }

  @override
  void dispose() {
    _couponCtrl.dispose();
    _cardNumberCtrl.dispose();
    _cardHolderCtrl.dispose();
    _expMonthCtrl.dispose();
    _expYearCtrl.dispose();
    _cvvCtrl.dispose();
    _savedCardCvvCtrl.dispose();
    _walletPhoneCtrlRef?.dispose();
    _walletOtpCtrl.dispose();
    super.dispose();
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

  bool _canPayDirectly() {
    final profile = ref.read(profileProvider).valueOrNull;
    if (profile != null) {
      if (profile.isTitular) return true;
      if (profile.permissions.isNotEmpty) {
        return profile.permissions.contains('finance.pay') ||
            profile.permissions.contains('activities.pay');
      }
    }
    final auth = ref.read(authProvider);
    return auth?.isTitular ?? true;
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static (String, String)? _parseTimeRange(String? rangeStr) {
    if (rangeStr == null || rangeStr.isEmpty) return null;
    final m = RegExp(r'(\d{2}:\d{2}).*?(\d{2}:\d{2})').firstMatch(rangeStr);
    if (m == null) return null;
    return (m.group(1)!, m.group(2)!);
  }

  List<String> _computeUpcomingClinicDates() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDt = DateTime.tryParse(widget.clinic.startDate) ?? today;
    final endDt = DateTime.tryParse(widget.clinic.endDate) ?? startDt;
    DateTime cursor = startDt.isAfter(today)
        ? DateTime(startDt.year, startDt.month, startDt.day)
        : today;
    final last = DateTime(endDt.year, endDt.month, endDt.day);
    final dates = <String>[];
    int guard = 0;
    while (!cursor.isAfter(last) && guard < 370) {
      if (widget.clinic.weekdays.contains(cursor.weekday)) {
        dates.add(_ymd(cursor));
      }
      cursor = cursor.add(const Duration(days: 1));
      guard++;
    }
    return dates;
  }

  String? _ineligibilityReason(
    _ClinicBeneficiaryEntry b,
    List<FamilyAgendaItem> agendaItems,
    Set<String> clinicDatesSet,
  ) {
    if (b.clubAccess.isNotEmpty) {
      final normalized =
          b.clubAccess.map((c) => (c == 9 || c == 30) ? 2 : c).toSet();
      if (!normalized.contains(widget.clinic.clubId)) {
        return 'Sin acceso a ${widget.clinic.clubName} en su membresía';
      }
    }

    if (widget.clinic.enrolledSocioIds.contains(b.id) ||
        (b.entityIdStr.isNotEmpty &&
            widget.clinic.enrolledMemberNumbers.contains(b.entityIdStr))) {
      return 'Ya está inscrito en el Ciclo ${widget.clinic.currentCycle} de esta clínica';
    }

    // Validar no-empalme de horario en el MISMO club (contra Actividades y otras Clínicas)
    final socioStr = b.id.toString();
    final cStart = widget.clinic.startTime;
    final cEnd = widget.clinic.endTime;
    if (cStart.length >= 5 && cEnd.length >= 5 && clinicDatesSet.isNotEmpty) {
      for (final ag in agendaItems) {
        if (ag.isMatch || ag.tipo != 'clase') continue;
        if (ag.socioId.isNotEmpty && ag.socioId != socioStr) continue;
        if (ag.clubId != null && ag.clubId != widget.clinic.clubId) continue;

        final agDate = ag.fechaSesion != null && ag.fechaSesion!.length >= 10
            ? ag.fechaSesion!.substring(0, 10)
            : _ymd(DateTime.fromMillisecondsSinceEpoch(ag.timestamp * 1000));
        if (!clinicDatesSet.contains(agDate)) continue;

        final parsed = _parseTimeRange(ag.timeRange);
        if (parsed == null) continue;
        final (exStart, exEnd) = parsed;
        if (cStart.compareTo(exEnd) < 0 && cEnd.compareTo(exStart) > 0) {
          final cleanAct =
              ClFormatters.activityName(ag.title.split('·').first.trim());
          return 'Empalma con $cleanAct ($exStart a $exEnd) en ${widget.clinic.clubName}';
        }
      }
    }

    return null;
  }

  List<_ClinicBeneficiaryEntry> _buildFamilyMembers(
    List<FamilyAgendaItem> agendaItems,
    Set<String> clinicDatesSet,
  ) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final authMember = ref.watch(authProvider);
    final list = <_ClinicBeneficiaryEntry>[];

    if (profile != null) {
      final rawTitular =
          profile.fullname.replaceFirst(RegExp(r'^\d+\s*'), '').trim();
      list.add(
        _ClinicBeneficiaryEntry(
          id: int.tryParse(profile.id) ?? 0,
          entityId: int.tryParse(profile.entityid) ?? 0,
          entityIdStr: profile.entityid.trim(),
          rawName: profile.fullname.trim(),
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
          _ClinicBeneficiaryEntry(
            id: int.tryParse(m.id) ?? 0,
            entityId: int.tryParse(m.membershipNumber) ?? 0,
            entityIdStr: m.membershipNumber.trim(),
            rawName: m.fullname.trim(),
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
        _ClinicBeneficiaryEntry(
          id: int.tryParse(authMember.id) ?? 0,
          entityId: int.tryParse(authMember.membershipNumber) ?? 0,
          entityIdStr: authMember.membershipNumber.trim(),
          rawName: authMember.fullName.trim(),
          cleanName: ClFormatters.memberName(raw),
          roleLabel: authMember.isTitular ? 'Tú · titular' : 'Tú · asociado',
          age: authMember.age,
          isTitular: authMember.isTitular,
          clubAccess: const [],
        ),
      );
    }

    if (!_beneficiariesInitialized && list.isNotEmpty) {
      final firstEligible = list
          .where((m) =>
              _ineligibilityReason(m, agendaItems, clinicDatesSet) == null)
          .firstOrNull;
      if (firstEligible != null) {
        _selectedBeneficiaryIds.add(firstEligible.id);
      }
      _beneficiariesInitialized = true;
    }

    return list;
  }

  int get _maxAllowedSelection {
    final extraOvercap =
        (_appliedCoupon != null && _appliedCoupon!.allowsOvercapacity) ? 1 : 0;
    final cap = widget.clinic.cupoDisponible + extraOvercap;
    return cap > 0 ? cap : 1; // Permitir seleccionar 1 si va a aplicar cupón en el paso 2
  }

  double _computeTotalAmount(int selectedCount) {
    if (!widget.clinic.tieneCosto || selectedCount <= 0) return 0.0;
    final billableCount =
        _appliedCoupon != null ? (selectedCount - 1).clamp(0, 99) : selectedCount;
    return billableCount * widget.clinic.price;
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

  Future<void> _applyCoupon() async {
    final raw = _couponCtrl.text.trim();
    if (raw.isEmpty) {
      ToastAlerts.showError(context, 'Ingresa el código de tu cupón.');
      return;
    }
    setState(() => _isValidatingCoupon = true);
    try {
      final valid = await ref.read(clinicsProvider.notifier).validateCoupon(
            clinicId: widget.clinic.id,
            couponCode: raw,
          );
      if (!mounted) return;
      setState(() {
        _appliedCoupon = valid;
      });
      ToastAlerts.showSuccess(
        context,
        'Cupón ${valid.couponCode} aplicado correctamente.',
      );
    } catch (e) {
      if (!mounted) return;
      ToastAlerts.showError(
        context,
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _isValidatingCoupon = false);
    }
  }

  Future<void> _submitEnrollment(
    List<_ClinicBeneficiaryEntry> selectedMembers,
  ) async {
    if (selectedMembers.isEmpty) {
      ToastAlerts.showError(context, 'Selecciona al menos a una persona.');
      return;
    }

    if (!_termsAccepted) {
      ToastAlerts.showError(
        context,
        'Acepta los términos y condiciones para continuar.',
      );
      return;
    }

    // Validar cupo RN-02 antes de enviar
    final overcapSeats =
        (_appliedCoupon != null && _appliedCoupon!.allowsOvercapacity) ? 1 : 0;
    final regularNeeded =
        (selectedMembers.length - overcapSeats).clamp(0, 99);
    if (regularNeeded > widget.clinic.cupoDisponible) {
      ToastAlerts.showError(
        context,
        widget.clinic.isFull
            ? 'Esta clínica está llena. Ingresa y aplica un cupón de sobrecupo válido para continuar.'
            : 'Solo quedan ${widget.clinic.cupoDisponible} lugares disponibles.',
      );
      return;
    }

    final totalAmount = _computeTotalAmount(selectedMembers.length);
    final isTitularReq = totalAmount > 0 && _paymentMethod == 'titular_request';
    final isCardCharge = totalAmount > 0 && !isTitularReq;

    final wallet = ref.read(karloPayWalletProvider);
    final savedCards = ref.read(karloPayCardsProvider).valueOrNull ?? const [];
    final activeSavedCard = _resolveActiveSavedCard(savedCards);

    // Validar datos de tarjeta ANTES de crear cualquier pre-registro en backend
    String cleanPan = '';
    String cleanHolder = '';
    String cleanExpM = '';
    String cleanExpY = '';
    String cleanCvv = '';

    if (isCardCharge) {
      if (!wallet.isSessionValid) {
        ToastAlerts.showError(
          context,
          'Verifica primero tu número celular por WhatsApp para habilitar KarloPay.',
        );
        return;
      }

      if (_paymentMethod == 'card_saved' && activeSavedCard != null) {
        final expectedLen = activeSavedCard.expectedCvvLength;
        cleanCvv = _savedCardCvvCtrl.text.replaceAll(RegExp(r'\D'), '');
        if (cleanCvv.length != expectedLen) {
          ToastAlerts.showError(
            context,
            'Ingresa los $expectedLen dígitos del CVV de tu tarjeta ${activeSavedCard.maskedSummary}.',
          );
          return;
        }
      } else {
        cleanPan = _cardNumberCtrl.text.replaceAll(RegExp(r'\D'), '');
        cleanHolder = _cardHolderCtrl.text.trim().toUpperCase();
        cleanExpM = _expMonthCtrl.text.replaceAll(RegExp(r'\D'), '');
        cleanExpY = _expYearCtrl.text.replaceAll(RegExp(r'\D'), '');
        cleanCvv = _cvvCtrl.text.replaceAll(RegExp(r'\D'), '');

        if (!KarloPaySavedCard.isLuhnValid(cleanPan)) {
          ToastAlerts.showError(
            context,
            'Revisa los 16 dígitos de tu tarjeta.',
          );
          return;
        }
        if (cleanHolder.length < 3) {
          ToastAlerts.showError(
            context,
            'Ingresa el nombre del titular como aparece en la tarjeta.',
          );
          return;
        }
        if (!KarloPaySavedCard.isExpiryValid(cleanExpM, cleanExpY)) {
          ToastAlerts.showError(
            context,
            'La fecha de vencimiento (MM/AA) no es válida o ya expiró.',
          );
          return;
        }
        if (cleanCvv.length != 3) {
          ToastAlerts.showError(
            context,
            'Ingresa los 3 dígitos del código de seguridad (CVV).',
          );
          return;
        }
      }
    }

    setState(() => _isSubmitting = true);
    try {
      // Aceptar términos si estaban pendientes
      if (_termsStatus != null &&
          _termsStatus!.required &&
          !_termsStatus!.accepted &&
          _termsStatus!.terminos != null) {
        await ref.read(termsProvider).acceptTerms(
              'actividades',
              _termsStatus!.terminos!.version,
              _termsStatus!.terminos!.id,
            );
      }

      final studentsPayload = <Map<String, dynamic>>[];
      for (int i = 0; i < selectedMembers.length; i++) {
        final m = selectedMembers[i];
        studentsPayload.add({
          'socio_id': m.id,
          'full_name': m.rawName,
          'member_number': m.entityIdStr,
          if (i == 0 && _appliedCoupon != null)
            'coupon_code': _appliedCoupon!.couponCode,
        });
      }

      final mode = totalAmount <= 0
          ? 'free'
          : (isTitularReq ? 'titular_request' : 'card');

      final enrollData =
          await ref.read(clinicsProvider.notifier).inscribirClinica(
                clinicId: widget.clinic.id,
                students: studentsPayload,
                paymentMode: mode,
                phone: wallet.phoneNumber,
                refreshCatalog: !isCardCharge,
              );

      if (isCardCharge) {
        final checkoutToken = enrollData['checkout_token']?.toString() ?? '';
        final karloOrderId =
            int.tryParse(enrollData['karlopay_order_id']?.toString() ?? '');
        if (checkoutToken.isEmpty) {
          throw Exception('No se pudo inicializar la sesión de pago.');
        }

        if (_paymentMethod == 'card_saved' && activeSavedCard != null) {
          await ref.read(karloPaySdkServiceProvider).chargeSavedCardAndReconcile(
                checkoutToken: checkoutToken,
                karloOrderId: karloOrderId,
                savedCardId: activeSavedCard.numericId,
                methodPayment: activeSavedCard.methodPayment,
                formatPayment: activeSavedCard.formatPayment,
                bankFees: activeSavedCard.bankFees,
                cardHolder: activeSavedCard.cardHolder,
                securityCode: cleanCvv,
              );
        } else {
          if (_saveNewCardForFuture && wallet.canSaveNewCard) {
            try {
              final saved =
                  await ref.read(karloPayCardsProvider.notifier).saveNewCard(
                        cardNumberDigits: cleanPan,
                        cardHolder: cleanHolder,
                        expMonth: cleanExpM,
                        expYearTwoDigits: cleanExpY,
                        securityCode: cleanCvv,
                      );
              await ref
                  .read(karloPaySdkServiceProvider)
                  .chargeSavedCardAndReconcile(
                    checkoutToken: checkoutToken,
                    karloOrderId: karloOrderId,
                    savedCardId: saved.numericId,
                    methodPayment: saved.methodPayment,
                    formatPayment: saved.formatPayment,
                    bankFees: saved.bankFees,
                    cardHolder: saved.cardHolder,
                    securityCode: cleanCvv,
                  );
            } catch (_) {
              await ref.read(clinicsProvider.notifier).procesarPagoKarloPay(
                    checkoutToken: checkoutToken,
                    cardNumber: cleanPan,
                    cardHolder: cleanHolder,
                    expirationMonth: cleanExpM.padLeft(2, '0'),
                    expirationYear: cleanExpY.padLeft(2, '0'),
                    securityCode: cleanCvv,
                    methodPayment: _cardType,
                  );
            }
          } else {
            await ref.read(clinicsProvider.notifier).procesarPagoKarloPay(
                  checkoutToken: checkoutToken,
                  cardNumber: cleanPan,
                  cardHolder: cleanHolder,
                  expirationMonth: cleanExpM.padLeft(2, '0'),
                  expirationYear: cleanExpY.padLeft(2, '0'),
                  securityCode: cleanCvv,
                  methodPayment: _cardType,
                );
          }
        }
      }

      final rawEnrList = (enrollData['enrollments'] as List?) ?? const [];
      final passes = rawEnrList
          .map((e) =>
              ClinicEnrolledPass.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      // Refrescar catálogo de clínicas y agenda familiar sin bloquear la transición
      ref.read(clinicsProvider.notifier).fetchClinics(isBackgroundRefresh: true);
      ref.invalidate(familyAgendaProvider);

      if (!mounted) return;
      setState(() {
        _completedPasses = passes;
        _completedPendingTitular = isTitularReq;
        _enrollmentCompleted = true;
      });
    } catch (e) {
      if (!mounted) return;
      ToastAlerts.showError(
        context,
        e.toString().replaceFirst('Exception: ', '').trim(),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final cleanClinicName = ClFormatters.activityName(widget.clinic.name);

    if (_enrollmentCompleted) {
      return _buildSuccessView(context, cleanClinicName);
    }

    final agendaItems =
        ref.watch(familyAgendaProvider).valueOrNull ?? const [];
    final clinicDatesSet = _computeUpcomingClinicDates().toSet();
    final members = _buildFamilyMembers(agendaItems, clinicDatesSet);
    final selectedMembers = members
        .where((m) =>
            _selectedBeneficiaryIds.contains(m.id) &&
            _ineligibilityReason(m, agendaItems, clinicDatesSet) == null)
        .toList();

    final stages = const [
      _ClinicWizardStage.beneficiary,
      _ClinicWizardStage.reviewPay,
    ];
    final currentStage = stages[_stageIndex];
    final totalAmount = _computeTotalAmount(selectedMembers.length);

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ClDetailTopBar(
            title: '$cleanClinicName · Ciclo ${widget.clinic.currentCycle}',
            onBack: () {
              if (_stageIndex > 0) {
                setState(() => _stageIndex--);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
          body: Column(
            children: [
              // Barra de progreso de 2 pasos
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ClTokens.marginCompact,
                  ClTokens.space2,
                  ClTokens.marginCompact,
                  ClTokens.space3,
                ),
                child: ResponsiveContainer(
                  padding: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: List.generate(stages.length, (i) {
                          final active = i <= _stageIndex;
                          return Expanded(
                            child: Container(
                              height: 4,
                              margin: EdgeInsets.only(
                                right: i == stages.length - 1 ? 0 : 8,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? cs.primary
                                    : cs.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Paso ${_stageIndex + 1} de ${stages.length}',
                        style: tt.labelMedium
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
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
                    child: currentStage == _ClinicWizardStage.beneficiary
                        ? _buildBeneficiaryStage(
                            context,
                            members,
                            agendaItems,
                            clinicDatesSet,
                            cleanClinicName,
                          )
                        : _buildReviewPayStage(
                            context,
                            selectedMembers,
                            cleanClinicName,
                            totalAmount,
                          ),
                  ),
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
                  color: cs.surface.withValues(alpha: 0.95),
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                child: ResponsiveContainer(
                  padding: 0,
                  child: SizedBox(
                    height: ClTokens.buttonHeight,
                    child: FilledButton(
                      onPressed: _isSubmitting
                          ? null
                          : () {
                              if (currentStage ==
                                  _ClinicWizardStage.beneficiary) {
                                if (selectedMembers.isEmpty) {
                                  ToastAlerts.showError(
                                    context,
                                    'Selecciona al menos a un integrante elegible.',
                                  );
                                  return;
                                }
                                setState(() => _stageIndex = 1);
                              } else {
                                _submitEnrollment(selectedMembers);
                              }
                            },
                      child: Text(
                        _isSubmitting
                            ? 'Procesando...'
                            : (currentStage == _ClinicWizardStage.beneficiary
                                ? 'Continuar'
                                : (totalAmount <= 0
                                    ? 'Confirmar inscripción'
                                    : (_paymentMethod == 'titular_request'
                                        ? 'Solicitar pago al titular'
                                        : 'Pagar \$${totalAmount.toStringAsFixed(0)} MXN e inscribir'))),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBeneficiaryStage(
    BuildContext context,
    List<_ClinicBeneficiaryEntry> members,
    List<FamilyAgendaItem> agendaItems,
    Set<String> clinicDatesSet,
    String cleanClinicName,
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
          '$cleanClinicName · ${widget.clinic.daysOfWeek} (${widget.clinic.timeRange})',
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: ClTokens.space5),
        ClCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < members.length; i++) ...[
                if (i > 0) Divider(color: cs.outlineVariant, height: 1),
                Builder(builder: (_) {
                  final m = members[i];
                  final reason =
                      _ineligibilityReason(m, agendaItems, clinicDatesSet);
                  final eligible = reason == null;
                  final selected =
                      _selectedBeneficiaryIds.contains(m.id) && eligible;

                  return InkWell(
                    onTap: eligible
                        ? () {
                            setState(() {
                              if (_selectedBeneficiaryIds.contains(m.id)) {
                                if (_selectedBeneficiaryIds.length > 1) {
                                  _selectedBeneficiaryIds.remove(m.id);
                                }
                              } else {
                                if (_selectedBeneficiaryIds.length >=
                                    _maxAllowedSelection) {
                                  ToastAlerts.showError(
                                    context,
                                    widget.clinic.isFull
                                        ? 'Cupo lleno: aplica tu cupón de sobrecupo en el siguiente paso.'
                                        : 'Solo quedan $_maxAllowedSelection lugares disponibles en este ciclo.',
                                  );
                                  return;
                                }
                                _selectedBeneficiaryIds.add(m.id);
                              }
                            });
                          }
                        : null,
                    borderRadius:
                        BorderRadius.circular(ClTokens.radiusLargeIncreased),
                    child: Padding(
                      padding: const EdgeInsets.all(ClTokens.space5),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: !eligible
                                ? cs.onSurface.withValues(alpha: 0.25)
                                : (selected ? cs.primary : cs.onSurfaceVariant),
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
                                        : cs.onSurface.withValues(alpha: 0.42),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  reason ?? m.roleLabel,
                                  style: tt.bodySmall?.copyWith(
                                    color: reason != null
                                        ? cs.error
                                        : cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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

  Widget _buildReviewPayStage(
    BuildContext context,
    List<_ClinicBeneficiaryEntry> selectedMembers,
    String cleanClinicName,
    double totalAmount,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final canPay = _canPayDirectly();
    final wallet = ref.watch(karloPayWalletProvider);
    final savedCardsAsync = ref.watch(karloPayCardsProvider);
    final savedCards = savedCardsAsync.valueOrNull ?? const [];
    final activeSavedCard = _resolveActiveSavedCard(savedCards);

    if (!_walletPhoneSyncedFromProfile &&
        _walletPhoneCtrl.text.isEmpty &&
        wallet.phoneNumber.isNotEmpty) {
      _walletPhoneCtrl.text = wallet.phoneNumber;
      _walletPhoneSyncedFromProfile = true;
    }

    if (!_didAutoSyncSavedCards &&
        canPay &&
        wallet.isSessionValid &&
        !savedCardsAsync.isLoading) {
      _didAutoSyncSavedCards = true;
      if (savedCards.isNotEmpty) {
        _paymentMethod = 'card_saved';
        _selectedSavedCardId ??= activeSavedCard?.id;
      } else {
        _paymentMethod = 'card_new';
        _saveNewCardForFuture = true;
      }
    }

    final periodRange = ClinicSubscriptionView.formatCycleDateRange(
      widget.clinic.startDate,
      widget.clinic.endDate,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          totalAmount > 0 ? 'Revisa y paga' : 'Revisa y confirma',
          style: tt.headlineLarge?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space2),
        Text(
          'Verifica los datos de tu inscripción al Ciclo ${widget.clinic.currentCycle}.',
          style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: ClTokens.space5),

        // 1. Resumen de la Clínica
        ClCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ClListItem(
                icon: Icons.emoji_events_outlined,
                overline: 'Clínica deportiva',
                title: '$cleanClinicName · Ciclo ${widget.clinic.currentCycle}',
                subtitle:
                    '${widget.clinic.clubName}, ${widget.clinic.areaName ?? "Área deportiva"}',
              ),
              Divider(color: cs.outlineVariant, height: 1),
              ClListItem(
                icon: Icons.event_repeat_rounded,
                overline: 'Periodo y horario',
                title: periodRange,
                subtitle:
                    '${widget.clinic.daysOfWeek} · ${widget.clinic.timeRange} (${widget.clinic.durationStr})',
              ),
              Divider(color: cs.outlineVariant, height: 1),
              ClListItem(
                icon: Icons.people_outline_rounded,
                overline: selectedMembers.length == 1
                    ? 'Participante'
                    : 'Participantes (${selectedMembers.length})',
                title: selectedMembers.map((m) => m.cleanName).join(', '),
              ),
              Divider(color: cs.outlineVariant, height: 1),
              ClListItem(
                icon: Icons.receipt_long_outlined,
                overline: 'Total a pagar',
                title: totalAmount <= 0
                    ? '\$0 MXN (Cubierto)'
                    : '\$${totalAmount.toStringAsFixed(2)} MXN',
                subtitle: _appliedCoupon != null
                    ? 'Cupón ${_appliedCoupon!.couponCode} aplicado (-100% en 1 inscripción)'
                    : null,
              ),
            ],
          ),
        ),

        const SizedBox(height: ClTokens.space4),

        // 2. Cupón de excepción / sobrecupo (CUP-XXXXXX-QR)
        ClCard(
          padding: const EdgeInsets.all(ClTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () =>
                    setState(() => _couponSectionOpen = !_couponSectionOpen),
                child: Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 20,
                      color: context.clColors.accent,
                    ),
                    const SizedBox(width: ClTokens.space3),
                    Expanded(
                      child: Text(
                        _appliedCoupon != null
                            ? 'Cupón aplicado: ${_appliedCoupon!.couponCode}'
                            : '¿Tienes un cupón de excepción o reposición?',
                        style: tt.titleSmall?.copyWith(color: cs.onSurface),
                      ),
                    ),
                    Icon(
                      _couponSectionOpen
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              if (_appliedCoupon != null) ...[
                const SizedBox(height: ClTokens.space3),
                Row(
                  children: [
                    const ClStatusBadge(
                      label: '100% autorizado',
                      variant: ClBadgeVariant.success,
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() => _appliedCoupon = null),
                      child: const Text('Quitar cupón'),
                    ),
                  ],
                ),
              ] else if (_couponSectionOpen) ...[
                const SizedBox(height: ClTokens.space3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _couponCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Código de cupón',
                          hintText: 'Ej. CUP-A1B2C3-QR',
                          prefixIcon: Icon(Icons.confirmation_number_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: ClTokens.space3),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(112, 54),
                      ),
                      onPressed: _isValidatingCoupon ? null : _applyCoupon,
                      child: Text(
                        _isValidatingCoupon ? 'Validando...' : 'Aplicar',
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // 3. Método de pago KarloPay (solo si el total > 0)
        if (totalAmount > 0) ...[
          const SizedBox(height: ClTokens.space5),
          if (!canPay)
            const ClBanner(
              title: 'Autorización del titular',
              message:
                  'Enviaremos la solicitud de pago al titular de tu membresía para completar tu inscripción.',
              variant: ClBannerVariant.info,
            )
          else
            _buildKarloPayWalletSection(
              context,
              wallet: wallet,
              savedCardsAsync: savedCardsAsync,
              savedCards: savedCards,
              activeSavedCard: activeSavedCard,
              selectedMembers: selectedMembers,
              totalAmount: totalAmount,
            ),
        ],

        // 4. Términos y condiciones
        if (_termsStatus != null && _termsStatus!.required) ...[
          const SizedBox(height: ClTokens.space4),
          ClCard(
            padding: const EdgeInsets.symmetric(
              horizontal: ClTokens.space4,
              vertical: ClTokens.space3,
            ),
            child: Row(
              children: [
                Checkbox(
                  value: _termsAccepted,
                  onChanged: (v) => setState(() => _termsAccepted = v ?? false),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      final term = _termsStatus?.terminos;
                      if (term != null) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (ctx) => TermsConditionsView(
                              title: 'Reglamento deportivo y clínicas',
                              content: term.contenido,
                              version: term.version.toString(),
                              onAccept: () {
                                setState(() => _termsAccepted = true);
                                Navigator.of(ctx).pop();
                              },
                            ),
                          ),
                        );
                      } else {
                        setState(() => _termsAccepted = !_termsAccepted);
                      }
                    },
                    child: Text(
                      'Acepto el reglamento deportivo y términos de clínicas.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurface),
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

  Widget _buildKarloPayWalletSection(
    BuildContext context, {
    required KarloPayWalletState wallet,
    required AsyncValue<List<KarloPaySavedCard>> savedCardsAsync,
    required List<KarloPaySavedCard> savedCards,
    required KarloPaySavedCard? activeSavedCard,
    required List<_ClinicBeneficiaryEntry> selectedMembers,
    required double totalAmount,
  }) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final hasUnlockedCards = wallet.isSessionValid && savedCards.isNotEmpty;
    final isUsingNewCard = !hasUnlockedCards || _paymentMethod == 'card_new';
    final totalStr = '\$${totalAmount.toStringAsFixed(0)} MXN';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pago seguro con KarloPay',
          style: tt.titleMedium?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space3),

        // Paso A: Verificación OTP de Phone Wallet antes de listar tarjetas o capturar nueva
        if (!wallet.isSessionValid)
          ClCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '1. Verifica tu billetera KarloPay',
                  style: tt.titleSmall?.copyWith(color: cs.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  'Confirma tu número de WhatsApp para consultar tus tarjetas guardadas o pagar con una nueva.',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: ClTokens.space4),
                TextField(
                  controller: _walletPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (val) =>
                      ref.read(karloPayWalletProvider.notifier).updatePhone(val),
                  decoration: const InputDecoration(
                    labelText: 'Celular (10 dígitos)',
                    counterText: '',
                    prefixIcon: Icon(Icons.phone_iphone_rounded),
                  ),
                ),
                const SizedBox(height: ClTokens.space3),
                OutlinedButton.icon(
                  onPressed: wallet.isSendingOtp
                      ? null
                      : () async {
                          _walletOtpCtrl.clear();
                          final purpose = wallet.hasCardsOnPhone == false
                              ? 'save_card'
                              : 'verify';
                          await ref
                              .read(karloPayWalletProvider.notifier)
                              .sendOtp(purpose: purpose);
                        },
                  icon: wallet.isSendingOtp
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chat_outlined, size: 18),
                  label: Text(
                    wallet.isSendingOtp
                        ? 'Enviando código...'
                        : (wallet.otpSent
                            ? 'Reenviar código por WhatsApp'
                            : 'Enviar código por WhatsApp'),
                  ),
                ),
                if (wallet.otpSent) ...[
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
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(116, 54),
                        ),
                        onPressed: wallet.isValidatingOtp
                            ? null
                            : () async {
                                final ok = await ref
                                    .read(karloPayWalletProvider.notifier)
                                    .validateOtpAndLoadCards(
                                        _walletOtpCtrl.text);
                                if (ok && mounted) {
                                  final cards = ref
                                          .read(karloPayCardsProvider)
                                          .valueOrNull ??
                                      const [];
                                  setState(() {
                                    if (cards.isEmpty) {
                                      _paymentMethod = 'card_new';
                                      _saveNewCardForFuture = true;
                                    } else {
                                      _paymentMethod = 'card_saved';
                                      _selectedSavedCardId =
                                          _resolveActiveSavedCard(cards)?.id;
                                    }
                                  });
                                }
                              },
                        child: Text(
                          wallet.isValidatingOtp ? 'Validando...' : 'Validar',
                        ),
                      ),
                    ],
                  ),
                ],
                if (wallet.statusMessage != null) ...[
                  const SizedBox(height: ClTokens.space3),
                  Text(
                    wallet.statusMessage!,
                    style:
                        tt.bodySmall?.copyWith(color: context.clColors.accent),
                  ),
                ],
                if (wallet.errorMessage != null) ...[
                  const SizedBox(height: ClTokens.space3),
                  Text(
                    wallet.errorMessage!,
                    style: tt.bodySmall?.copyWith(color: cs.error),
                  ),
                ],
              ],
            ),
          )
        else if (savedCardsAsync.isLoading)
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
                    'Consultando tus tarjetas guardadas en KarloPay...',
                    style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          )
        else ...[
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
                        _ClinicSavedCardSelectorTile(
                          card: card,
                          selected: isSelected,
                          isTop: idx == 0,
                          cvvController: _savedCardCvvCtrl,
                          amountLabel: totalStr,
                          onSelect: () {
                            if (_selectedSavedCardId != card.id) {
                              _savedCardCvvCtrl.clear();
                            }
                            setState(() {
                              _paymentMethod = 'card_saved';
                              _selectedSavedCardId = card.id;
                            });
                          },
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
                        ),
                      ],
                    );
                  }),
                  Divider(color: cs.outlineVariant, height: 1),
                  _ClinicPaymentOptionTile(
                    selected: isUsingNewCard,
                    title: 'Usar o guardar otra tarjeta',
                    subtitle:
                        'Paga con una tarjeta distinta de crédito o débito',
                    trailingIcon: Icons.add_card_rounded,
                    isBottom: true,
                    onTap: () => setState(() {
                      _paymentMethod = 'card_new';
                    }),
                  ),
                ],
              ),
            ),
          ] else ...[
            ClBanner(
              title: 'No tienes tarjetas guardadas aún',
              message:
                  'Tu celular +52 ${wallet.phoneNumber} ya está verificado. Captura tu tarjeta abajo y activa la opción para guardarla en tu Phone Wallet.',
              variant: ClBannerVariant.info,
            ),
            const SizedBox(height: ClTokens.space3),
          ],
          if (isUsingNewCard) ...[
            if (hasUnlockedCards) const SizedBox(height: ClTokens.space4),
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
                    decoration: InputDecoration(
                      labelText: 'Nombre del titular',
                      hintText: selectedMembers.firstOrNull?.cleanName
                              .toUpperCase() ??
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
                              color:
                                  cs.onSurfaceVariant.withValues(alpha: 0.55),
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
                              color:
                                  cs.onSurfaceVariant.withValues(alpha: 0.55),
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
                              color:
                                  cs.onSurfaceVariant.withValues(alpha: 0.55),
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
                          !wallet.canSaveNewCard &&
                          !wallet.otpSent &&
                          !wallet.isSendingOtp) {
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
                      wallet.canSaveNewCard
                          ? 'Quedará asociada a tu celular +52 ${wallet.phoneNumber} en KarloPay.'
                          : 'Al activar esta opción, valida el código de WhatsApp arriba y captura los datos de tu tarjeta.',
                      style: tt.bodySmall?.copyWith(
                        color: wallet.canSaveNewCard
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
      ],
    );
  }

  Widget _buildSuccessView(BuildContext context, String cleanClinicName) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final periodRange = ClinicSubscriptionView.formatCycleDateRange(
      widget.clinic.startDate,
      widget.clinic.endDate,
    );

    return Stack(
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: ClDetailTopBar(
            title: 'Inscripción registrada',
            onBack: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(ClTokens.marginCompact),
            child: ResponsiveContainer(
              padding: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClBanner(
                    title: _completedPendingTitular
                        ? 'Solicitud enviada al titular'
                        : '¡Quedaste inscrito en $cleanClinicName!',
                    message: _completedPendingTitular
                        ? 'En cuanto el titular autorice el pago, tu Pase QR de acceso a cancha se activará automáticamente en Mis clases.'
                        : 'Tu inscripción al Ciclo ${widget.clinic.currentCycle} ($periodRange) está confirmada. Presenta este QR en cancha con tu profesor.',
                    variant: _completedPendingTitular
                        ? ClBannerVariant.info
                        : ClBannerVariant.success,
                  ),
                  const SizedBox(height: ClTokens.space5),
                  if (!_completedPendingTitular)
                    for (final pass in _completedPasses) ...[
                      ClCard(
                        padding: const EdgeInsets.all(ClTokens.space5),
                        child: Column(
                          children: [
                            ClStatusBadge(
                              label: 'Pase QR · Ciclo ${pass.cycleNumber}',
                              variant: ClBadgeVariant.success,
                              icon: Icons.qr_code_2_rounded,
                            ),
                            const SizedBox(height: ClTokens.space4),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(ClTokens.radiusLarge),
                                border: Border.all(color: cs.outlineVariant),
                              ),
                              child: QrImageView(
                                data: pass.qrToken,
                                version: QrVersions.auto,
                                size: 190,
                                padding: EdgeInsets.zero,
                              ),
                            ),
                            const SizedBox(height: ClTokens.space3),
                            Text(
                              ClFormatters.memberName(
                                pass.fullName
                                    .replaceFirst(RegExp(r'^\d+\s*'), '')
                                    .trim(),
                              ),
                              style: tt.titleMedium?.copyWith(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.clinic.daysOfWeek} · ${widget.clinic.timeRange} · ${widget.clinic.clubName}',
                              textAlign: TextAlign.center,
                              style: tt.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                            const SizedBox(height: ClTokens.space3),
                            TextButton.icon(
                              onPressed: () => showClinicQrPassSheet(
                                context: context,
                                clinicName: widget.clinic.name,
                                cycleNumber: pass.cycleNumber,
                                qrToken: pass.qrToken,
                                studentName: pass.fullName,
                                memberNumber: pass.memberNumber,
                                scheduleSummary:
                                    '${widget.clinic.daysOfWeek} · ${widget.clinic.timeRange}',
                                locationSummary:
                                    '${widget.clinic.clubName}, ${widget.clinic.areaName ?? "Área deportiva"}',
                                periodLabel:
                                    'Ciclo ${pass.cycleNumber} · $periodRange',
                              ),
                              icon: const Icon(Icons.fullscreen_rounded),
                              label: const Text('Ampliar pase QR'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: ClTokens.space4),
                    ],
                  const SizedBox(height: ClTokens.space3),
                  SizedBox(
                    height: ClTokens.buttonHeight,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const MisClasesScreen(),
                          ),
                          (route) => route.isFirst,
                        );
                      },
                      icon: const Icon(Icons.qr_code_2_rounded),
                      label: const Text('Ir a Mis clases y pases QR'),
                    ),
                  ),
                  const SizedBox(height: ClTokens.space3),
                  SizedBox(
                    height: ClTokens.buttonHeightCompact,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context)
                          .popUntil((route) => route.isFirst),
                      child: const Text('Volver a Actividades'),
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

class _ClinicSavedCardSelectorTile extends StatelessWidget {
  final KarloPaySavedCard card;
  final bool selected;
  final bool isTop;
  final TextEditingController cvvController;
  final String amountLabel;
  final VoidCallback onSelect;
  final VoidCallback? onDelete;

  const _ClinicSavedCardSelectorTile({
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
                            LengthLimitingTextInputFormatter(
                              card.expectedCvvLength,
                            ),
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
                              color:
                                  cs.onSurfaceVariant.withValues(alpha: 0.55),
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

class _ClinicPaymentOptionTile extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final IconData trailingIcon;
  final VoidCallback onTap;
  final bool isBottom;

  const _ClinicPaymentOptionTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.trailingIcon,
    required this.onTap,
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
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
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
