import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/widgets/cl_backdrop.dart';
import 'package:app_arzsuite/core/widgets/cl_components.dart';
import 'package:app_arzsuite/core/widgets/toast_alerts.dart';
import 'package:app_arzsuite/core/network/api_endpoints.dart';
import 'package:app_arzsuite/core/providers/global_providers.dart';
import 'package:app_arzsuite/core/auth/biometric_auth.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../home/views/home_view.dart';
import '../../summer_course/models/member.dart';
import 'terms_acceptance_view.dart';

/// Recorrido 01 · Primera entrada (Pantallas 1.1 Bienvenida, 1.2 Número de socio, 1.3 Código de WhatsApp).
class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

enum _AuthStep {
  welcome,    // 1.1 Bienvenida
  memberId,   // 1.2 Número de socio
  otpCode,    // 1.3 Código de WhatsApp
}

class _LoginViewState extends ConsumerState<LoginView> {
  _AuthStep _step = _AuthStep.welcome;
  final _userController = TextEditingController();
  final _codeController = TextEditingController();
  final FocusNode _codeFocusNode = FocusNode();

  bool _isLoading = false;
  String? _fieldError;
  final BiometricAuth _localAuth = BiometricAuth();
  bool _hasBiometricsSaved = false;
  String _savedFullName = 'Socio';
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    _checkSavedBiometrics();
    _userController.addListener(() {
      if (_fieldError != null) {
        setState(() => _fieldError = null);
      } else {
        setState(() {});
      }
    });
    _codeController.addListener(() {
      if (_fieldError != null) {
        setState(() => _fieldError = null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _userController.dispose();
    _codeController.dispose();
    _codeFocusNode.dispose();
    super.dispose();
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _checkSavedBiometrics() async {
    if (kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool('use_biometrics') ?? false;
    if (saved && mounted) {
      final savedUser = prefs.getString('saved_username');
      final savedName = prefs.getString('saved_user_fullname') ?? 'Socio';
      if (savedUser != null) _userController.text = savedUser;

      setState(() {
        _hasBiometricsSaved = true;
        _savedFullName = savedName;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _authenticateWithBiometrics();
      });
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    if (kIsWeb) return;
    try {
      final isAvailable =
          await _localAuth.canCheckBiometrics() || await _localAuth.isDeviceSupported();
      if (!isAvailable) return;

      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Inicia sesión con tu Face ID o Huella Digital',
      );

      if (didAuthenticate && mounted) {
        setState(() => _isLoading = true);
        final prefs = await SharedPreferences.getInstance();
        final savedRefreshToken = prefs.getString('saved_refresh_token');

        if (savedRefreshToken == null || savedRefreshToken.isEmpty) {
          ToastAlerts.showWarning(
              context, 'Tu sesión ha expirado, inicia sesión con código por favor.');
          setState(() => _isLoading = false);
          return;
        }

        try {
          final dio = ref.read(apiClientProvider).dio;
          final response = await dio.post(
            ApiEndpoints.refreshSocio,
            data: {'refresh_token': savedRefreshToken},
          );

          if (mounted) {
            final userData = response.data['data']['socio'];
            final memberType = (userData['app_role'] ?? 'titular').toString();
            final permissions = List<String>.from(response.data['data']['permissions'] ?? []);
            final accessToken = response.data['data']['access_token'];
            final newRefreshToken = response.data['data']['refresh_token'];
            final username = userData['entityid'] ?? '';
            final savedId = userData['id'].toString();

            if (newRefreshToken != null) {
              await prefs.setString('saved_refresh_token', newRefreshToken);
            }

            ref.read(apiClientNotifierProvider.notifier).updateToken(accessToken);

            final hasTerms = userData['app_terms_accepted'] ?? false;
            ref.read(authProvider.notifier).setLoggedInMember(
                  Member(
                    id: savedId,
                    membershipNumber: username,
                    firstName: userData['fullname'] ?? 'Socio',
                    lastName: '',
                    secondLastName: '',
                    memberType: memberType,
                    isTitular: memberType.toLowerCase() == 'titular' || memberType == '1',
                    token: accessToken,
                    permissions: permissions,
                    hasAcceptedTerms: hasTerms,
                  ),
                );
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => hasTerms ? const HomeView() : const TermsAcceptanceView(),
              ),
            );
          }
        } on DioException {
          if (mounted) {
            ToastAlerts.showError(context, 'Por seguridad, debes iniciar sesión de nuevo.');
            await prefs.setBool('use_biometrics', false);
            setState(() {
              _isLoading = false;
              _hasBiometricsSaved = false;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error using biometrics: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _requestWhatsAppCode() async {
    final rawUsername = _userController.text.trim();
    if (rawUsername.isEmpty && !kDebugMode) {
      setState(() => _fieldError = 'Escribe tu número de socio');
      return;
    }

    // En pruebas locales (kDebugMode), entrar directo sin enviar OTP por WhatsApp
    if (kDebugMode) {
      final debugUsername = rawUsername.isEmpty ? '1045701' : rawUsername;
      _userController.text = debugUsername;
      _codeController.text = '000000';
      await _handleLogin(isLocalBypass: true);
      return;
    }

    final username = rawUsername;
    setState(() {
      _isLoading = true;
      _fieldError = null;
    });

    try {
      final dio = ref.read(apiClientProvider).dio;
      final response = await dio.post(
        ApiEndpoints.requestAppCode,
        data: {'username': username},
      );

      if (mounted) {
        setState(() {
          _step = _AuthStep.otpCode;
        });
        _startResendCountdown();

        String codeMsg = 'Código enviado por WhatsApp';
        String? mockCode;
        if (response.data is Map &&
            response.data['data'] != null &&
            response.data['data']['mock_code'] != null) {
          mockCode = response.data['data']['mock_code'].toString();
          debugPrint('WhatsApp OTP MOCK CODE: $mockCode');
        }

        ToastAlerts.showSuccess(
          context,
          codeMsg,
          onTap: mockCode != null
              ? () {
                  setState(() {
                    _codeController.text = mockCode!;
                  });
                }
              : null,
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        String errorMsg =
            e.response?.data['message'] ?? 'No encontramos ese número de socio. Revisa los dígitos.';
        setState(() => _fieldError = errorMsg);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleLogin({bool isLocalBypass = false}) async {
    final username = _userController.text.trim();
    final password = _codeController.text.trim();
    if (password.isEmpty) {
      setState(() => _fieldError = 'Escribe el código que te enviamos');
      return;
    }

    setState(() {
      _isLoading = true;
      _fieldError = null;
    });

    try {
      final dio = ref.read(apiClientProvider).dio;
      final response = await dio.post(
        ApiEndpoints.loginAppCode,
        data: {
          'username': username,
          'password': password,
          'app_client': 'member_mobile',
        },
      );

      if (mounted) {
        final userData = response.data['data']['socio'] ?? response.data['data']['user'];
        final memberType = (userData['role'] ?? userData['app_role'] ?? 'titular').toString();
        final permissions = List<String>.from(response.data['data']['permissions'] ?? []);
        final mainId = userData['entityid'] ?? userData['username'] ?? username;

        String fName = userData['first_name']?.toString().trim() ?? '';
        if (fName.isEmpty) {
          fName = userData['fullname']?.toString().trim() ?? 'Socio';
        }
        final parts = fName.split(' ');
        while (parts.isNotEmpty && int.tryParse(parts.first) != null) {
          parts.removeAt(0);
        }
        fName = parts.isNotEmpty ? parts.join(' ') : 'Socio';

        final hasTerms = isLocalBypass ? true : (userData['app_terms_accepted'] ?? false);

        final mappedMember = Member(
          id: userData['id'].toString(),
          membershipNumber: mainId,
          firstName: fName,
          lastName: userData['last_name']?.toString().trim() ?? '',
          secondLastName: '',
          memberType: memberType,
          isTitular: memberType.toLowerCase() == 'titular' || memberType == '1',
          email: userData['email'],
          phone: userData['phone'],
          token: response.data['data']['access_token'],
          permissions: permissions,
          hasAcceptedTerms: hasTerms,
        );

        ref.read(apiClientNotifierProvider.notifier).updateToken(response.data['data']['access_token']);
        ref.read(authProvider.notifier).setLoggedInMember(mappedMember);

        final prefs = await SharedPreferences.getInstance();
        final isAvailable = !kIsWeb &&
            (await _localAuth.canCheckBiometrics() || await _localAuth.isDeviceSupported());
        if (isAvailable) {
          await prefs.setBool('use_biometrics', true);
          await prefs.setString('saved_username', mainId);
          await prefs.setString('saved_user_fullname', fName);
        }
        if (response.data['data']['refresh_token'] != null) {
          await prefs.setString('saved_refresh_token', response.data['data']['refresh_token']);
        }

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => hasTerms ? const HomeView() : const TermsAcceptanceView(),
          ),
        );
      }
    } on DioException catch (e) {
      if (isLocalBypass && kDebugMode && mounted) {
        final fallbackMember = Member(
          id: '1',
          membershipNumber: username.isEmpty ? '1045701' : username,
          firstName: 'Socio',
          lastName: 'Local',
          secondLastName: '',
          memberType: 'Titular',
          isTitular: true,
          token: 'local_debug_token',
          permissions: const [
            'dashboard.agenda',
            'dashboard.tournaments',
            'dashboard.medical',
            'dashboard.family',
          ],
          hasAcceptedTerms: true,
        );
        ref.read(apiClientNotifierProvider.notifier).updateToken('local_debug_token');
        ref.read(authProvider.notifier).setLoggedInMember(fallbackMember);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeView()),
        );
        return;
      }
      if (mounted) {
        String errorMsg =
            e.response?.data['message'] ?? 'El código no coincide. Revísalo e intenta de nuevo.';
        setState(() => _fieldError = errorMsg);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openWhatsAppHelp() async {
    const msg =
        'Hola, buen día. Soy socio del Centro Libanés y quiero entrar a la app, pero no tengo a la mano mi número de socio. ¿Me lo pueden compartir? Mi nombre completo es: ';
    final uri = Uri.parse('https://wa.me/525512345678?text=${Uri.encodeComponent(msg)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _callCobranza() async {
    final uri = Uri.parse('tel:5552289933');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  String _greetingByHour() {
    final h = DateTime.now().hour;
    if (h < 12) return 'BUENOS DÍAS';
    if (h < 19) return 'BUENAS TARDES';
    return 'BUENAS NOCHES';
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
            child: switch (_step) {
              _AuthStep.welcome => _buildWelcomeStep(context),
              _AuthStep.memberId => _buildMemberIdStep(context),
              _AuthStep.otpCode => _buildOtpCodeStep(context),
            },
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1.1 BIENVENIDA ("Bienvenidos a tu club")
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildWelcomeStep(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenHeight > 100 ? screenHeight * 0.50 : 360.0).clamp(260.0, 480.0);

    return SafeArea(
      key: const ValueKey('step_welcome'),
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minHeight = constraints.maxHeight.isFinite && constraints.maxHeight > 100
              ? constraints.maxHeight
              : 0.0;
          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 480,
                  minHeight: minHeight,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Collage fotográfico superior del club (Entregable 2 · 1.1 Bienvenida)
                    SizedBox(
                      height: heroHeight,
                      width: double.infinity,
                      child: const ClWelcomeCollage(),
                    ),
                    // Bloque inferior con logotipo, saludo, título y acción principal
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        ClTokens.marginCompact,
                        0,
                        ClTokens.marginCompact,
                        ClTokens.space7,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Logotipo vertical oficial: dorado+negro en modo claro, blanco íntegro en modo oscuro (Sección 2.7.4 y 2.7.5)
                          Image.asset(
                            'assets/images/logo-centro-libanes.png',
                            width: 132,
                            height: 76,
                            fit: BoxFit.contain,
                            color: isDark ? Colors.white : null,
                            colorBlendMode: isDark ? BlendMode.srcIn : null,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.park_rounded,
                              size: 52,
                              color: isDark ? Colors.white : cl.brand,
                            ),
                          ),
                          const SizedBox(height: ClTokens.space5),
                          Text(
                            _greetingByHour(),
                            style: context.clType.eyebrow.copyWith(color: cl.accent),
                          ),
                          const SizedBox(height: ClTokens.space2),
                          Text(
                            _hasBiometricsSaved
                                ? 'Hola de nuevo,\n$_savedFullName'
                                : 'Bienvenidos\na tu club',
                            textAlign: TextAlign.center,
                            style: tt.displaySmall?.copyWith(color: cs.onSurface),
                          ),
                          const SizedBox(height: ClTokens.space3),
                          Text(
                            'Tus clases, tu carnet y tu\nsalud, en un solo lugar.',
                            textAlign: TextAlign.center,
                            style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: ClTokens.space7),
                          if (_hasBiometricsSaved) ...[
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _isLoading ? null : _authenticateWithBiometrics,
                                icon: const Icon(Icons.fingerprint_rounded, size: 22),
                                label: Text(_isLoading ? 'Verificando...' : 'Entrar con biometría'),
                              ),
                            ),
                            const SizedBox(height: ClTokens.space3),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _hasBiometricsSaved = false;
                                  _step = _AuthStep.memberId;
                                });
                              },
                              child: const Text('Entrar con mi número de socio'),
                            ),
                          ] else ...[
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () {
                                  setState(() {
                                    _step = _AuthStep.memberId;
                                  });
                                },
                                child: const Text('Entrar con mi número de socio'),
                              ),
                            ),
                            const SizedBox(height: ClTokens.space3),
                            TextButton(
                              onPressed: _callCobranza,
                              child: Text(
                                '¿Necesitas ayuda? Recepción de tu unidad',
                                style: tt.bodyMedium?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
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
        },
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1.2 PASO 1 DE 3: Escribe tu número de socio
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildMemberIdStep(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final memberText = _userController.text.trim();
    final canSubmit = (memberText.isNotEmpty || kDebugMode) && !_isLoading;

    return SingleChildScrollView(
      key: const ValueKey('step_member_id'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Portada superior con indicador de paso
              Stack(
                children: [
                  ClHeroCover(
                    height: 300,
                    topBadge: const _StepProgressIndicator(currentStep: 1, totalSteps: 3),
                    eyebrow: 'PASO 1 DE 3',
                    title: 'Escribe tu número de socio',
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ClDetailTopBar(
                      title: '',
                      overPhoto: true,
                      onBack: () => setState(() => _step = _AuthStep.welcome),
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
                        'Te enviaremos un código por WhatsApp al número registrado en tu membresía.',
                        style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space6),
                      ClTextField(
                        label: 'Número de socio',
                        controller: _userController,
                        hintText: 'Ej. 1045701',
                        helperText: 'Hasta 7 dígitos',
                        errorText: _fieldError,
                        prefixIcon: Icons.badge_outlined,
                        keyboardType: TextInputType.number,
                        maxLength: 7,
                      ),
                      const SizedBox(height: ClTokens.space6),
                      // Tarjeta "¿No sabes tu número?" (Pantalla 1.2)
                      ClCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿No sabes tu número?',
                              style: tt.titleSmall?.copyWith(color: cs.onSurface),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Servicio de Cobranza del club te lo da. Si eres dependiente, pide el tuyo.',
                              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                            ),
                            const SizedBox(height: ClTokens.space5),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: ClTokens.buttonHeightCompact,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                      ),
                                      onPressed: _callCobranza,
                                      icon: const Icon(Icons.call_outlined, size: 18),
                                      label: const Text(
                                        'Llamar',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: ClTokens.space3),
                                Expanded(
                                  child: SizedBox(
                                    height: ClTokens.buttonHeightCompact,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                      ),
                                      onPressed: _openWhatsAppHelp,
                                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                                      label: const Text(
                                        'WhatsApp',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: ClTokens.space7),
                      FilledButton(
                        onPressed: canSubmit ? _requestWhatsAppCode : null,
                        child: Text(_isLoading ? 'Enviando código...' : 'Enviar código'),
                      ),
                      if (memberText.isEmpty) ...[
                        const SizedBox(height: ClTokens.space3),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.info_outline_rounded, size: 16, color: cs.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Text(
                              'Escribe tu número de socio para continuar',
                              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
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
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1.3 PASO 2 DE 3: Escribe el código que te enviamos (6 celdas visibles)
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildOtpCodeStep(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final code = _codeController.text.trim();
    final canContinue = code.length >= 4 && !_isLoading;

    return SingleChildScrollView(
      key: const ValueKey('step_otp_code'),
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
                    topBadge: const _StepProgressIndicator(currentStep: 2, totalSteps: 3),
                    eyebrow: 'PASO 2 DE 3',
                    title: 'Escribe el código que te enviamos',
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ClDetailTopBar(
                      title: '',
                      overPhoto: true,
                      onBack: () => setState(() => _step = _AuthStep.memberId),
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
                        'Lo mandamos por WhatsApp al teléfono registrado del socio ${_userController.text.trim()}.',
                        style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: ClTokens.space6),
                      Text(
                        'Código de 6 dígitos',
                        style: tt.labelMedium?.copyWith(color: cs.onSurface),
                      ),
                      const SizedBox(height: ClTokens.space3),
                      // 6 celdas visibles (Sección 3.2.1: "El código de verificación se ve: no se tapa con puntos")
                      _SixDigitCodeField(
                        controller: _codeController,
                        focusNode: _codeFocusNode,
                        onSubmitted: (_) {
                          if (canContinue) _handleLogin();
                        },
                      ),
                      if (_fieldError != null) ...[
                        const SizedBox(height: ClTokens.space3),
                        Row(
                          children: [
                            Icon(Icons.error_outline_rounded, size: 16, color: cs.error),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _fieldError!,
                                style: tt.bodySmall?.copyWith(color: cs.error),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: ClTokens.space3),
                        Text(
                          'Se completa solo si tu teléfono lo permite.',
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: ClTokens.space5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '¿No te llegó?',
                            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          if (_resendSeconds > 0)
                            Text(
                              'Reenviar en 0:${_resendSeconds.toString().padLeft(2, '0')}',
                              style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            )
                          else
                            GestureDetector(
                              onTap: _isLoading ? null : _requestWhatsAppCode,
                              child: Text(
                                'Reenviar código',
                                style: tt.labelMedium?.copyWith(color: cl.accent),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: ClTokens.space8),
                      FilledButton(
                        onPressed: canContinue ? _handleLogin : null,
                        child: Text(_isLoading ? 'Verificando...' : 'Continuar'),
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
}

class _StepProgressIndicator extends StatelessWidget {
  final int currentStep;
  final int totalSteps;

  const _StepProgressIndicator({
    required this.currentStep,
    required this.totalSteps,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(totalSteps, (i) {
        final active = i < currentStep;
        return Container(
          width: 24,
          height: 4,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFFE0C563)
                : Colors.white.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }
}

/// Campo de código de verificación de 6 celdas (`comp.codeField`: alto 60, radio 12, gap 8, dígito 26).
class _SixDigitCodeField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String>? onSubmitted;

  const _SixDigitCodeField({
    required this.controller,
    required this.focusNode,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final code = controller.text;

    return GestureDetector(
      onTap: () => focusNode.requestFocus(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Campo oculto que captura el teclado numérico y autofill de SMS/WhatsApp
          Opacity(
            opacity: 0.0,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onSubmitted: onSubmitted,
            ),
          ),
          Row(
            children: List.generate(6, (index) {
              final char = index < code.length ? code[index] : '';
              final isCurrent = index == code.length || (code.length == 6 && index == 5);
              return Expanded(
                child: Container(
                  height: ClTokens.codeCellHeight,
                  margin: EdgeInsets.only(right: index < 5 ? ClTokens.space3 : 0),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                    border: Border.all(
                      color: isCurrent ? cs.primary : cs.outline,
                      width: isCurrent ? 2 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    char,
                    style: context.clType.dataLarge.copyWith(
                      color: cs.onSurface,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
