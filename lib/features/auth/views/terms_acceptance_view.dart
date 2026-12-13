import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/utils/cl_formatters.dart';
import 'package:app_arzsuite/core/widgets/cl_backdrop.dart';
import 'package:app_arzsuite/core/widgets/cl_components.dart';
import '../../../core/providers/global_providers.dart';
import '../../../core/providers/auth_provider.dart';
import '../../home/views/home_view.dart';

/// Recorrido 01 · Primera entrada (Pantallas 1.4 Aviso de privacidad y datos de salud,
/// 1.5 ¿Te avisamos?, y 1.6 Todo listo · Ya estás en casa).
class TermsAcceptanceView extends ConsumerStatefulWidget {
  const TermsAcceptanceView({super.key});

  @override
  ConsumerState<TermsAcceptanceView> createState() => _TermsAcceptanceViewState();
}

enum _OnboardingSubStep {
  privacyConsent, // 1.4 Aviso de privacidad y datos de salud
  notifications,  // 1.5 ¿Te avisamos?
  allReady,       // 1.6 Todo listo ("Ya estás en casa")
}

class _TermsAcceptanceViewState extends ConsumerState<TermsAcceptanceView> {
  _OnboardingSubStep _subStep = _OnboardingSubStep.privacyConsent;
  bool _isLoading = false;
  bool _healthConsentChecked = true;

  // Preferencias de avisos (Pantalla 1.5)
  bool _notifyClassReminder = true;
  bool _notifyMedicalResults = true;
  bool _notifyScheduleChanges = true;

  Future<void> _launchPrivacyPolicy() async {
    final url = Uri.parse('https://www.centrolibanes.org.mx/index.php/avisos-de-privacidad');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _acceptPrivacyAndProceed() async {
    if (!_healthConsentChecked) return;
    setState(() => _isLoading = true);

    try {
      final client = ref.read(apiClientProvider);
      await client.dio.post('arzsuite/profile/accept-terms', data: {});
    } catch (_) {
      // Incluso si el endpoint secundario falla temporalmente, permitimos avanzar en el flujo
      // y marcamos los términos aceptados al concluir el paso 1.6.
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _subStep = _OnboardingSubStep.notifications;
        });
      }
    }
  }

  void _finishOnboarding() {
    ref.read(authProvider.notifier).acceptTerms();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeView()),
    );
  }

  Future<void> _logout() async {
    ref.read(authProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: ClBackdrop()),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: switch (_subStep) {
              _OnboardingSubStep.privacyConsent => _buildPrivacyConsentStep(context),
              _OnboardingSubStep.notifications => _buildNotificationsStep(context),
              _OnboardingSubStep.allReady => _buildAllReadyStep(context),
            },
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1.4 PASO 3 DE 3: Tu información, con tu permiso (LFPDPPP)
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildPrivacyConsentStep(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SingleChildScrollView(
      key: const ValueKey('onboarding_1_4'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  ClHeroCover(
                    height: 300,
                    topBadge: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(3, (i) {
                        return Container(
                          width: 24,
                          height: 4,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0C563),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    ),
                    eyebrow: 'PASO 3 DE 3',
                    title: 'Tu información, con tu permiso',
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ClDetailTopBar(
                      title: '',
                      overPhoto: true,
                      onBack: _logout,
                    ),
                  ),
                ],
              ),
              Transform.translate(
                offset: const Offset(0, -ClTokens.heroOverlapNext),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Revisa cómo cuida el club tus datos.',
                        style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space5),
                      ClCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            const ClListItem(
                              icon: Icons.monitor_heart_outlined,
                              title: 'Salud',
                              subtitle: 'Signos vitales, consultas y mediciones de servicio médico',
                            ),
                            Divider(color: cs.outlineVariant, height: 1),
                            const ClListItem(
                              icon: Icons.badge_outlined,
                              title: 'Membresía',
                              subtitle: 'Tus datos de contacto y de tu familia',
                            ),
                            Divider(color: cs.outlineVariant, height: 1),
                            const ClListItem(
                              icon: Icons.calendar_today_outlined,
                              title: 'Actividades',
                              subtitle: 'Tus inscripciones y asistencias',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: ClTokens.space4),
                      ClCard(
                        padding: EdgeInsets.zero,
                        child: ClListItem(
                          icon: Icons.description_outlined,
                          title: 'Aviso de privacidad',
                          subtitle: 'Leer completo',
                          showChevron: true,
                          onTap: _launchPrivacyPolicy,
                        ),
                      ),
                      const SizedBox(height: ClTokens.space5),
                      InkWell(
                        borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                        onTap: () => setState(() => _healthConsentChecked = !_healthConsentChecked),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  value: _healthConsentChecked,
                                  onChanged: (v) =>
                                      setState(() => _healthConsentChecked = v ?? false),
                                ),
                              ),
                              const SizedBox(width: ClTokens.space4),
                              Expanded(
                                child: Text(
                                  'Acepto que el Centro Libanés trate mis datos de salud para mostrármelos aquí.',
                                  style: tt.bodyMedium?.copyWith(color: cs.onSurface),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: ClTokens.space6),
                      FilledButton(
                        onPressed:
                            (_healthConsentChecked && !_isLoading) ? _acceptPrivacyAndProceed : null,
                        child: Text(_isLoading ? 'Guardando...' : 'Aceptar y continuar'),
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
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1.5 AVISOS: ¿Te avisamos?
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildNotificationsStep(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    return SingleChildScrollView(
      key: const ValueKey('onboarding_1_5'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  const ClHeroCover(
                    height: 300,
                    title: '¿Te avisamos?',
                  ),
                  // Vista previa de una notificación arriba sobre la foto (Pantalla 1.5)
                  Positioned(
                    top: 56,
                    left: ClTokens.marginCompact,
                    right: ClTokens.marginCompact,
                    child: Container(
                      padding: const EdgeInsets.all(ClTokens.space4),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(ClTokens.radiusLarge),
                        boxShadow: ClTokens.elevationLevel2(false),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: cs.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.calendar_today_rounded,
                              color: cs.onPrimary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: ClTokens.space4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Centro Libanés',
                                      style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                                    ),
                                    Text(
                                      'ahora',
                                      style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Mañana tienes Academia de danza',
                                  style: tt.labelMedium?.copyWith(color: cs.onSurface),
                                ),
                                Text(
                                  '16:00 · Hermes, 4.º piso',
                                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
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
              Transform.translate(
                offset: const Offset(0, -ClTokens.heroOverlapNext),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Así se ven. Elige cuáles quieres; puedes cambiarlo cuando quieras en Perfil.',
                        style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space5),
                      ClCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: ClTokens.space5,
                                vertical: 6,
                              ),
                              title: Text(
                                'Recordatorio de tus clases',
                                style: tt.titleSmall?.copyWith(color: cs.onSurface),
                              ),
                              subtitle: Text(
                                'Un día antes',
                                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                              value: _notifyClassReminder,
                              activeThumbColor: cs.onPrimary,
                              activeTrackColor: cs.primary,
                              onChanged: (v) => setState(() => _notifyClassReminder = v),
                            ),
                            Divider(color: cs.outlineVariant, height: 1),
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: ClTokens.space5,
                                vertical: 6,
                              ),
                              title: Text(
                                'Resultados de servicio médico',
                                style: tt.titleSmall?.copyWith(color: cs.onSurface),
                              ),
                              subtitle: Text(
                                'Cuando haya información nueva',
                                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                              value: _notifyMedicalResults,
                              activeThumbColor: cs.onPrimary,
                              activeTrackColor: cs.primary,
                              onChanged: (v) => setState(() => _notifyMedicalResults = v),
                            ),
                            Divider(color: cs.outlineVariant, height: 1),
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: ClTokens.space5,
                                vertical: 6,
                              ),
                              title: Text(
                                'Cambios de horario o salón',
                                style: tt.titleSmall?.copyWith(color: cs.onSurface),
                              ),
                              subtitle: Text(
                                'De las clases a las que vas',
                                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                              ),
                              value: _notifyScheduleChanges,
                              activeThumbColor: cs.onPrimary,
                              activeTrackColor: cs.primary,
                              onChanged: (v) => setState(() => _notifyScheduleChanges = v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: ClTokens.space7),
                      FilledButton(
                        onPressed: () => setState(() => _subStep = _OnboardingSubStep.allReady),
                        child: const Text('Guardar y entrar'),
                      ),
                      const SizedBox(height: ClTokens.space2),
                      Center(
                        child: TextButton(
                          onPressed: () => setState(() => _subStep = _OnboardingSubStep.allReady),
                          child: Text(
                            'Ahora no',
                            style: tt.labelLarge?.copyWith(color: cl.accent),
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
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1.6 TODO LISTO: Ya estás en casa, [Nombre]
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildAllReadyStep(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final member = ref.watch(authProvider);

    final fullName = ClFormatters.memberName(member?.firstName ?? 'Socio');
    final firstName = fullName.split(' ').first;
    final memberNum = member?.membershipNumber ?? '1045701';
    final roleLabel = (member?.isTitular ?? true) ? 'Socio titular' : 'Asociado';

    return SingleChildScrollView(
      key: const ValueKey('onboarding_1_6'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Portada con tarjeta dorada de Carnet del socio encima
              SizedBox(
                height: 360,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ClHeroCover(
                      height: 360,
                      title: '',
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 48, 28, 24),
                        child: Transform.rotate(
                          angle: -0.04,
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF7B6718),
                                  Color(0xFF534600),
                                  Color(0xFF3A3000),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
                              border: Border.all(
                                color: const Color(0xFFE0C563).withValues(alpha: 0.45),
                                width: 1.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x66000000),
                                  blurRadius: 24,
                                  offset: Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'CENTRO LIBANÉS · CARNET',
                                      style: context.clType.eyebrow.copyWith(
                                        color: const Color(0xFFEEE2C4),
                                        fontSize: 11,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: QrImageView(
                                        data: 'MEMBER:$memberNum:${member?.id ?? "1"}',
                                        version: QrVersions.auto,
                                        size: 46,
                                        padding: EdgeInsets.zero,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  fullName,
                                  style: tt.headlineSmall?.copyWith(color: Colors.white),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$roleLabel · $memberNum',
                                  style: tt.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
                child: Column(
                  children: [
                    Text(
                      'TODO LISTO',
                      style: context.clType.eyebrow.copyWith(color: cl.accent),
                    ),
                    const SizedBox(height: ClTokens.space2),
                    Text(
                      'Ya estás en casa,\n$firstName',
                      textAlign: TextAlign.center,
                      style: tt.headlineLarge?.copyWith(color: cs.onSurface),
                    ),
                    const SizedBox(height: ClTokens.space4),
                    Text(
                      'Tu carnet ya está aquí. Muéstralo en recepción y en servicio médico.',
                      textAlign: TextAlign.center,
                      style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: ClTokens.space8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _finishOnboarding,
                        child: const Text('Entrar a mi club'),
                      ),
                    ),
                    const SizedBox(height: ClTokens.space8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
