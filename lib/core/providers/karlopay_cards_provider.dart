import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/profile/providers/profile_provider.dart';
import '../services/karlopay_sdk_service.dart';
import 'api_client_notifier.dart';
import 'auth_provider.dart';

/// Proveedor singleton del servicio KarloPay SDK v0.12.0 (Android `.aar` + iOS nativo + Web).
final karloPaySdkServiceProvider = Provider<KarloPaySdkService>((ref) {
  final apiClient = ref.watch(apiClientNotifierProvider);
  return KarloPaySdkService(apiClient.dio);
});

/// Modelo de tarjeta guardada en el Phone Wallet de KarloPay (`SavedCard`).
class KarloPaySavedCard {
  final String id;
  final int numericId;
  final String brand; // 'mastercard' | 'visa' | 'amex' | 'card'
  final String methodPayment; // valor original del SDK: 'visa' | 'mastercard' | 'american-express'
  final String formatPayment; // 'credit' | 'debit'
  final String bankFees; // p. ej. 'prosa'
  final String paymentAggregator; // p. ej. 'fiserv'
  final String last4;
  final String cardHolder;
  final bool isDefault;

  const KarloPaySavedCard({
    required this.id,
    required this.numericId,
    required this.brand,
    required this.methodPayment,
    required this.formatPayment,
    required this.bankFees,
    required this.paymentAggregator,
    required this.last4,
    required this.cardHolder,
    this.isDefault = false,
  });

  String get cardType => formatPayment.toLowerCase() == 'debit' ? 'debit' : 'credit';

  String get brandLabel {
    switch (brand) {
      case 'mastercard':
        return 'Mastercard';
      case 'visa':
        return 'Visa';
      case 'amex':
        return 'American Express';
      default:
        return 'Tarjeta';
    }
  }

  String get shortBrandBadge {
    switch (brand) {
      case 'mastercard':
        return 'MC';
      case 'visa':
        return 'VISA';
      case 'amex':
        return 'AMEX';
      default:
        return 'CARD';
    }
  }

  String get cardTypeLabel => cardType == 'debit' ? 'Débito' : 'Crédito';

  /// En Phone Wallet, KarloPay no expone fecha de expiración en `listCards`; mostramos el agregador/tipo.
  String get expiryLabel => cardTypeLabel;

  int get expectedCvvLength => 3;

  String get maskedSummary => '$brandLabel •••• $last4';

  KarloPaySavedCard copyWith({bool? isDefault}) {
    return KarloPaySavedCard(
      id: id,
      numericId: numericId,
      brand: brand,
      methodPayment: methodPayment,
      formatPayment: formatPayment,
      bankFees: bankFees,
      paymentAggregator: paymentAggregator,
      last4: last4,
      cardHolder: cardHolder,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  factory KarloPaySavedCard.fromSdkMap(
    Map<String, dynamic> map, {
    required String defaultHolder,
    bool isDefault = false,
  }) {
    final numId = int.tryParse(map['id']?.toString() ?? '') ?? 0;
    final rawMethod = (map['methodPayment']?.toString() ?? 'visa').toLowerCase();
    final rawFormat = (map['formatPayment']?.toString() ?? 'credit').toLowerCase();
    String normalizedBrand = 'card';
    if (rawMethod.contains('visa')) {
      normalizedBrand = 'visa';
    } else if (rawMethod.contains('master')) {
      normalizedBrand = 'mastercard';
    } else if (rawMethod.contains('amex') || rawMethod.contains('american')) {
      normalizedBrand = 'amex';
    }

    return KarloPaySavedCard(
      id: numId.toString(),
      numericId: numId,
      brand: normalizedBrand,
      methodPayment: rawMethod,
      formatPayment: rawFormat == 'debit' ? 'debit' : 'credit',
      bankFees: map['bankFees']?.toString() ?? 'prosa',
      paymentAggregator: map['paymentAggregator']?.toString() ?? 'fiserv',
      last4: map['lastFour']?.toString() ?? '0000',
      cardHolder: defaultHolder,
      isDefault: isDefault,
    );
  }

  static String detectBrand(String digits) {
    if (digits.startsWith('4')) return 'visa';
    if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(digits)) return 'mastercard';
    if (RegExp(r'^3[47]').hasMatch(digits)) return 'amex';
    return 'card';
  }

  /// Valida algoritmo de Luhn para evitar enviar PANs mal tecleados antes de crear orden en KarloPay.
  static bool isLuhnValid(String digits) {
    final clean = digits.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 15 || clean.length > 16) return false;
    int sum = 0;
    bool alternate = false;
    for (int i = clean.length - 1; i >= 0; i--) {
      int n = int.parse(clean[i]);
      if (alternate) {
        n *= 2;
        if (n > 9) n -= 9;
      }
      sum += n;
      alternate = !alternate;
    }
    return sum % 10 == 0;
  }

  /// Valida que la fecha MM / AA no esté vencida respecto al mes/año actual.
  static bool isExpiryValid(String expMonth, String expYearTwoDigits) {
    final mm = int.tryParse(expMonth) ?? 0;
    final yy = int.tryParse(expYearTwoDigits) ?? -1;
    if (mm < 1 || mm > 12 || yy < 0) return false;
    final fullYear = 2000 + yy;
    final now = DateTime.now();
    if (fullYear < now.year) return false;
    if (fullYear == now.year && mm < now.month) return false;
    return true;
  }
}

/// Estado reactivo de la sesión Phone Wallet (celular + OTP WhatsApp + tarjetas desbloqueadas).
class KarloPayWalletState {
  final String phoneNumber;
  final String lada;
  final bool isCheckingPhone;
  final bool? hasCardsOnPhone;
  final bool isSendingOtp;
  final bool otpSent;
  final String activePurpose; // 'verify' | 'save_card'
  final bool isValidatingOtp;
  final bool otpVerified;
  final int? phoneWalletId;
  final DateTime? sessionExpiresAt;
  final String? errorMessage;
  final String? statusMessage;

  const KarloPayWalletState({
    required this.phoneNumber,
    this.lada = '521',
    this.isCheckingPhone = false,
    this.hasCardsOnPhone,
    this.isSendingOtp = false,
    this.otpSent = false,
    this.activePurpose = 'verify',
    this.isValidatingOtp = false,
    this.otpVerified = false,
    this.phoneWalletId,
    this.sessionExpiresAt,
    this.errorMessage,
    this.statusMessage,
  });

  bool get isSessionValid {
    if (!otpVerified) return false;
    if (sessionExpiresAt == null) return true;
    return DateTime.now().isBefore(sessionExpiresAt!);
  }

  bool get canSaveNewCard => isSessionValid && activePurpose == 'save_card';

  KarloPayWalletState copyWith({
    String? phoneNumber,
    String? lada,
    bool? isCheckingPhone,
    bool? hasCardsOnPhone,
    bool clearHasCards = false,
    bool? isSendingOtp,
    bool? otpSent,
    String? activePurpose,
    bool? isValidatingOtp,
    bool? otpVerified,
    int? phoneWalletId,
    DateTime? sessionExpiresAt,
    String? errorMessage,
    bool clearError = false,
    String? statusMessage,
    bool clearStatus = false,
  }) {
    return KarloPayWalletState(
      phoneNumber: phoneNumber ?? this.phoneNumber,
      lada: lada ?? this.lada,
      isCheckingPhone: isCheckingPhone ?? this.isCheckingPhone,
      hasCardsOnPhone: clearHasCards ? null : (hasCardsOnPhone ?? this.hasCardsOnPhone),
      isSendingOtp: isSendingOtp ?? this.isSendingOtp,
      otpSent: otpSent ?? this.otpSent,
      activePurpose: activePurpose ?? this.activePurpose,
      isValidatingOtp: isValidatingOtp ?? this.isValidatingOtp,
      otpVerified: otpVerified ?? this.otpVerified,
      phoneWalletId: phoneWalletId ?? this.phoneWalletId,
      sessionExpiresAt: sessionExpiresAt ?? this.sessionExpiresAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
    );
  }
}

final karloPayWalletProvider =
    StateNotifierProvider<KarloPayWalletNotifier, KarloPayWalletState>((ref) {
  final sdk = ref.watch(karloPaySdkServiceProvider);
  final profile = ref.watch(profileProvider).valueOrNull;
  final rawPhone = (profile?.phone ?? '').replaceAll(RegExp(r'\D'), '');
  final clean10 = rawPhone.length > 10
      ? rawPhone.substring(rawPhone.length - 10)
      : rawPhone;
  return KarloPayWalletNotifier(sdk, ref, initialPhone: clean10);
});

class KarloPayWalletNotifier extends StateNotifier<KarloPayWalletState> {
  final KarloPaySdkService _sdk;
  final Ref _ref;

  KarloPayWalletNotifier(
    this._sdk,
    this._ref, {
    required String initialPhone,
  }) : super(KarloPayWalletState(phoneNumber: initialPhone)) {
    if (initialPhone.length == 10) {
      checkHasSavedCards(initialPhone);
    }
  }

  void updatePhone(String phoneDigits) {
    final clean = phoneDigits.replaceAll(RegExp(r'\D'), '');
    if (clean == state.phoneNumber) return;
    _sdk.clearWalletOtpSession();
    state = KarloPayWalletState(
      phoneNumber: clean,
      lada: state.lada,
    );
    _ref.read(karloPayCardsProvider.notifier).clearCards();
    if (clean.length == 10) {
      checkHasSavedCards(clean);
    }
  }

  Future<void> checkHasSavedCards([String? phone]) async {
    final target = (phone ?? state.phoneNumber).replaceAll(RegExp(r'\D'), '');
    if (target.length < 10) return;
    state = state.copyWith(isCheckingPhone: true, clearError: true);
    try {
      final has = await _sdk.hasSavedCards(phoneNumber: target);
      if (mounted && state.phoneNumber == target) {
        state = state.copyWith(
          isCheckingPhone: false,
          hasCardsOnPhone: has,
        );
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(isCheckingPhone: false);
      }
    }
  }

  Future<bool> sendOtp({String purpose = 'verify'}) async {
    final clean = state.phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (clean.length != 10) {
      state = state.copyWith(
        errorMessage: 'Ingresa los 10 dígitos del número de celular registrado en WhatsApp.',
      );
      return false;
    }

    state = state.copyWith(
      isSendingOtp: true,
      activePurpose: purpose,
      clearError: true,
      clearStatus: true,
    );
    try {
      final res = await _sdk.sendWalletOtp(
        phoneNumber: clean,
        lada: state.lada,
        purpose: purpose,
      );
      final mins = res['expiresIn'] ?? 5;
      state = state.copyWith(
        isSendingOtp: false,
        otpSent: true,
        activePurpose: purpose,
        statusMessage: 'Código enviado por WhatsApp al +52 $clean (vigencia $mins min).',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSendingOtp: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<bool> validateOtpAndLoadCards(String otpCode) async {
    final cleanCode = otpCode.replaceAll(RegExp(r'\D'), '');
    if (cleanCode.length < 4) {
      state = state.copyWith(
        errorMessage: 'Ingresa el código de 4 dígitos que recibiste por WhatsApp.',
      );
      return false;
    }

    state = state.copyWith(
      isValidatingOtp: true,
      clearError: true,
      clearStatus: true,
    );
    try {
      final res = await _sdk.validateWalletOtp(
        code: cleanCode,
        phoneNumber: state.phoneNumber,
        purpose: state.activePurpose,
      );
      final expiresStr = res['expiresAt']?.toString() ?? '';
      final parsedExpiry = DateTime.tryParse(expiresStr) ??
          DateTime.now().add(const Duration(minutes: 15));
      final walletId = int.tryParse(res['phoneWalletId']?.toString() ?? '');

      state = state.copyWith(
        isValidatingOtp: false,
        otpVerified: true,
        phoneWalletId: walletId,
        sessionExpiresAt: parsedExpiry,
        statusMessage: 'Billetera verificada correctamente.',
      );

      await _ref.read(karloPayCardsProvider.notifier).fetchSavedCards();
      return true;
    } catch (e) {
      state = state.copyWith(
        isValidatingOtp: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }
}

final karloPayCardsProvider = StateNotifierProvider<KarloPayCardsNotifier,
    AsyncValue<List<KarloPaySavedCard>>>((ref) {
  final sdk = ref.watch(karloPaySdkServiceProvider);
  final authMember = ref.watch(authProvider);
  final rawName = (authMember?.fullName ?? 'SOCIO CENTRO LIBANES')
      .replaceFirst(RegExp(r'^\d+\s*'), '')
      .trim()
      .toUpperCase();
  final holderName = rawName.isEmpty ? 'SOCIO CENTRO LIBANES' : rawName;
  return KarloPayCardsNotifier(sdk, defaultHolder: holderName);
});

class KarloPayCardsNotifier
    extends StateNotifier<AsyncValue<List<KarloPaySavedCard>>> {
  final KarloPaySdkService _sdk;
  final String defaultHolder;

  KarloPayCardsNotifier(
    this._sdk, {
    required this.defaultHolder,
  }) : super(const AsyncValue.data([]));

  void clearCards() {
    state = const AsyncValue.data([]);
  }

  /// Consulta la lista real de tarjetas guardadas en KarloPay (requiere sesión OTP validada).
  Future<List<KarloPaySavedCard>> fetchSavedCards() async {
    state = const AsyncValue.loading();
    try {
      final rawList = await _sdk.listSavedCards();
      final mapped = <KarloPaySavedCard>[];
      for (int i = 0; i < rawList.length; i++) {
        mapped.add(
          KarloPaySavedCard.fromSdkMap(
            rawList[i],
            defaultHolder: defaultHolder,
            isDefault: i == 0,
          ),
        );
      }
      state = AsyncValue.data(mapped);
      return mapped;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return const [];
    }
  }

  /// Guarda una nueva tarjeta en el Phone Wallet de KarloPay con validación de vigencia y duplicados.
  Future<KarloPaySavedCard> saveNewCard({
    required String cardNumberDigits,
    required String cardHolder,
    required String expMonth,
    required String expYearTwoDigits,
    required String securityCode,
  }) async {
    final cleanMonth = expMonth.padLeft(2, '0');
    final cleanYear = expYearTwoDigits.length > 2
        ? expYearTwoDigits.substring(expYearTwoDigits.length - 2)
        : expYearTwoDigits.padLeft(2, '0');

    if (!KarloPaySavedCard.isExpiryValid(cleanMonth, cleanYear)) {
      throw const KarloPaySdkException(
        code: 'ValidationError',
        message: 'La fecha de vencimiento ingresada ya expiró o no es válida.',
      );
    }

    final current = List<KarloPaySavedCard>.from(state.valueOrNull ?? const []);
    final last4 = cardNumberDigits.substring(cardNumberDigits.length - 4);
    final brand = KarloPaySavedCard.detectBrand(cardNumberDigits);
    final alreadyExists = current.any((c) => c.last4 == last4 && c.brand == brand);
    if (alreadyExists) {
      throw KarloPaySdkException(
        code: 'ValidationError',
        message: 'Ya tienes una tarjeta terminada en $last4 en tu billetera. Selecciónala o elimínala si deseas actualizar su vigencia.',
      );
    }

    final savedMap = await _sdk.saveCard(
      number: cardNumberDigits,
      securityCode: securityCode,
      expiryMonth: cleanMonth,
      expiryYear: cleanYear,
      cardHolder: cardHolder.trim().toUpperCase(),
    );

    final newCard = KarloPaySavedCard.fromSdkMap(
      savedMap,
      defaultHolder: cardHolder.trim().toUpperCase(),
      isDefault: current.isEmpty,
    );
    final updated = [newCard, ...current];
    state = AsyncValue.data(updated);
    return newCard;
  }

  Future<void> deleteCard(KarloPaySavedCard card) async {
    await _sdk.deleteSavedCard(card.numericId);
    final current = List<KarloPaySavedCard>.from(state.valueOrNull ?? const []);
    current.removeWhere((c) => c.id == card.id);
    if (current.isNotEmpty && !current.any((c) => c.isDefault)) {
      current[0] = current[0].copyWith(isDefault: true);
    }
    state = AsyncValue.data(current);
  }
}
