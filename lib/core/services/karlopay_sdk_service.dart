import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Excepción tipada del SDK de KarloPay (`KarloPayError` en Android/iOS).
class KarloPaySdkException implements Exception {
  final String code;
  final String message;
  final int? httpCode;
  final String? requestId;

  const KarloPaySdkException({
    required this.code,
    required this.message,
    this.httpCode,
    this.requestId,
  });

  @override
  String toString() => message;
}

/// Servicio centralizado que conecta con KarloPay SDK v0.12.0:
/// - **Android**: Directamente contra `com.karlopay:karlopay-android:0.12.0` (`.aar` oficial) vía `MethodChannel`.
/// - **iOS**: Contra `KarloPayIosBridge` nativo (`CryptoKit` AES-256-GCM + `Security` RSA-OAEP-256) vía el mismo `MethodChannel`.
/// - **Web**: Vía proxy seguro en `/api/checkout/wallet/*` del backend `centro` para evitar restricciones CORS del navegador.
class KarloPaySdkService {
  static const MethodChannel _channel =
      MethodChannel('mx.org.centrolibanes.arzsuite/karlopay_sdk');

  // Credenciales oficiales del usuario integrador SDK asignado por KarloPay para Centro Libanés (Producción).
  // Se mantienen únicamente en memoria durante el ciclo de pago (nunca en SharedPreferences ni logs).
  static const String _sdkEnvironment = 'production';
  static const String _sdkEmail = 'integraciones.centrolibanes.sdk@karlo.io';
  static const String _sdkPassword = r'Xn$8>K10';

  final Dio _backendDio;

  bool _nativeAuthenticated = false;
  String? _webOtpSessionToken;
  String? _webOtpPurpose;

  KarloPaySdkService(this._backendDio);

  bool get isNativeMobile => !kIsWeb;

  /// Garantiza que el SDK nativo (Android `.aar` / iOS nativo) esté inicializado y autenticado en memoria.
  Future<void> ensureNativeReady({bool forceRelogin = false}) async {
    if (kIsWeb) return;
    if (_nativeAuthenticated && !forceRelogin) return;

    try {
      await _channel.invokeMethod('initialize', {
        'environment': _sdkEnvironment,
      });
      await _channel.invokeMethod('login', {
        'email': _sdkEmail,
        'password': _sdkPassword,
      });
      _nativeAuthenticated = true;
    } on PlatformException catch (e) {
      _nativeAuthenticated = false;
      throw _mapPlatformException(e);
    }
  }

  /// Ejecuta una operación en el canal nativo con re-login automático ante 401/403 (`AuthenticationError`).
  Future<T> _invokeNativeWithRetry<T>(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    await ensureNativeReady();
    try {
      final res = await _channel.invokeMethod<T>(method, arguments);
      return res as T;
    } on PlatformException catch (e) {
      if (e.code == 'AuthenticationError') {
        await ensureNativeReady(forceRelogin: true);
        try {
          final retryRes = await _channel.invokeMethod<T>(method, arguments);
          return retryRes as T;
        } on PlatformException catch (e2) {
          throw _mapPlatformException(e2);
        }
      }
      throw _mapPlatformException(e);
    }
  }

  /// Consulta sin OTP si el teléfono o cliente ya tiene tarjetas guardadas en Phone Wallet.
  Future<bool> hasSavedCards({
    required String phoneNumber,
    int? customerId,
  }) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length < 10 && customerId == null) return false;

    if (isNativeMobile) {
      final res = await _invokeNativeWithRetry<dynamic>('hasSavedCards', {
        if (cleanPhone.isNotEmpty) 'phoneNumber': cleanPhone,
        if (customerId != null) 'customerId': customerId,
      });
      return res == true;
    }

    final response = await _backendDio.get(
      'checkout/wallet/has-cards',
      queryParameters: {
        if (cleanPhone.isNotEmpty) 'phoneNumber': cleanPhone,
        if (customerId != null) 'customerId': customerId,
      },
    );
    final data = _decodeBackendMap(response.data);
    return data['data'] is Map && data['data']['hasSavedCards'] == true;
  }

  /// Envía código OTP de 4 dígitos por WhatsApp al celular del socio (`purpose`: `'verify'` o `'save_card'`).
  Future<Map<String, dynamic>> sendWalletOtp({
    required String phoneNumber,
    String lada = '521',
    required String purpose,
    int? customerId,
    int? orderId,
  }) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
    final cleanLada = lada.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length < 10 && customerId == null) {
      throw const KarloPaySdkException(
        code: 'ValidationError',
        message: 'Ingresa un número de celular válido de 10 dígitos.',
      );
    }

    if (isNativeMobile) {
      final raw = await _invokeNativeWithRetry<dynamic>('sendWalletOtp', {
        'purpose': purpose,
        'phoneNumber': cleanPhone,
        'lada': cleanLada.isEmpty ? '521' : cleanLada,
        if (customerId != null) 'customerId': customerId,
        if (orderId != null) 'orderId': orderId,
      });
      return Map<String, dynamic>.from(raw as Map);
    }

    try {
      final response = await _backendDio.post('checkout/wallet/send-otp', data: {
        'purpose': purpose,
        'phoneNumber': cleanPhone,
        'lada': cleanLada.isEmpty ? '521' : cleanLada,
        if (customerId != null) 'customerId': customerId,
        if (orderId != null) 'orderId': orderId,
      });
      final data = _decodeBackendMap(response.data);
      if (data['success'] != true) {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: data['message']?.toString() ?? 'No se pudo enviar el código OTP.',
        );
      }
      return data['data'] is Map
          ? Map<String, dynamic>.from(data['data'] as Map)
          : <String, dynamic>{};
    } on DioException catch (e) {
      throw KarloPaySdkException(
        code: 'ApiError',
        message: _extractDioMsg(e, 'No se pudo enviar el código OTP por WhatsApp.'),
      );
    }
  }

  /// Valida el código OTP recibido por WhatsApp y abre sesión de Phone Wallet (~15 min en memoria).
  Future<Map<String, dynamic>> validateWalletOtp({
    required String code,
    required String phoneNumber,
    required String purpose,
    int? customerId,
    int? orderId,
  }) async {
    final cleanCode = code.replaceAll(RegExp(r'\D'), '');
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (cleanCode.length < 4) {
      throw const KarloPaySdkException(
        code: 'ValidationError',
        message: 'Ingresa el código de verificación recibido por WhatsApp.',
      );
    }

    if (isNativeMobile) {
      final raw = await _invokeNativeWithRetry<dynamic>('validateWalletOtp', {
        'code': cleanCode,
        'purpose': purpose,
        'phoneNumber': cleanPhone,
        if (customerId != null) 'customerId': customerId,
        if (orderId != null) 'orderId': orderId,
      });
      return Map<String, dynamic>.from(raw as Map);
    }

    try {
      final response = await _backendDio.post('checkout/wallet/validate-otp', data: {
        'code': cleanCode,
        'purpose': purpose,
        'phoneNumber': cleanPhone,
        if (customerId != null) 'customerId': customerId,
        if (orderId != null) 'orderId': orderId,
      });
      final data = _decodeBackendMap(response.data);
      if (data['success'] != true || data['data'] is! Map) {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: data['message']?.toString() ?? 'Código OTP inválido o expirado.',
        );
      }
      final out = Map<String, dynamic>.from(data['data'] as Map);
      _webOtpSessionToken = out['token']?.toString();
      _webOtpPurpose = purpose;
      return out;
    } on DioException catch (e) {
      throw KarloPaySdkException(
        code: 'ApiError',
        message: _extractDioMsg(e, 'Código OTP incorrecto o expirado.'),
      );
    }
  }

  /// Lista las tarjetas guardadas en el Phone Wallet del socio (requiere OTP validado en memoria).
  Future<List<Map<String, dynamic>>> listSavedCards() async {
    if (isNativeMobile) {
      final raw = await _invokeNativeWithRetry<dynamic>('listSavedCards');
      final list = (raw as List?) ?? const [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }

    if (_webOtpSessionToken == null || _webOtpSessionToken!.isEmpty) {
      throw const KarloPaySdkException(
        code: 'ConfigurationError',
        message: 'Valida primero el código OTP de WhatsApp para ver tus tarjetas.',
      );
    }
    try {
      final response = await _backendDio.get(
        'checkout/wallet/cards',
        queryParameters: {'otpSessionToken': _webOtpSessionToken},
      );
      final data = _decodeBackendMap(response.data);
      if (data['success'] != true) {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: data['message']?.toString() ?? 'No se pudieron listar las tarjetas.',
        );
      }
      final list = (data['data'] as List?) ?? const [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on DioException catch (e) {
      throw KarloPaySdkException(
        code: 'ApiError',
        message: _extractDioMsg(e, 'Error al consultar tarjetas guardadas.'),
      );
    }
  }

  /// Guarda una nueva tarjeta en Phone Wallet (requiere OTP con propósito `save_card`).
  Future<Map<String, dynamic>> saveCard({
    required String number,
    required String securityCode,
    required String expiryMonth,
    required String expiryYear,
    required String cardHolder,
  }) async {
    final cleanPan = number.replaceAll(RegExp(r'\D'), '');
    final cleanCvv = securityCode.replaceAll(RegExp(r'\D'), '');
    final mm = expiryMonth.replaceAll(RegExp(r'\D'), '').padLeft(2, '0');
    final rawYy = expiryYear.replaceAll(RegExp(r'\D'), '');
    final yy = rawYy.length > 2
        ? rawYy.substring(rawYy.length - 2)
        : rawYy.padLeft(2, '0');

    if (isNativeMobile) {
      final raw = await _invokeNativeWithRetry<dynamic>('saveCard', {
        'number': cleanPan,
        'securityCode': cleanCvv,
        'expiryMonth': mm,
        'expiryYear': yy,
        'cardHolder': cardHolder.trim(),
      });
      return Map<String, dynamic>.from(raw as Map);
    }

    if (_webOtpSessionToken == null || _webOtpPurpose != 'save_card') {
      throw const KarloPaySdkException(
        code: 'ConfigurationError',
        message: 'Se requiere validar un código OTP con propósito de guardado (save_card).',
      );
    }
    try {
      final response = await _backendDio.post('checkout/wallet/save-card', data: {
        'otpSessionToken': _webOtpSessionToken,
        'number': cleanPan,
        'securityCode': cleanCvv,
        'expiryMonth': mm,
        'expiryYear': yy,
        'cardHolder': cardHolder.trim(),
      });
      final data = _decodeBackendMap(response.data);
      if (data['success'] != true || data['data'] is! Map) {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: data['message']?.toString() ?? 'No se pudo guardar la tarjeta.',
        );
      }
      return Map<String, dynamic>.from(data['data'] as Map);
    } on DioException catch (e) {
      throw KarloPaySdkException(
        code: 'ApiError',
        message: _extractDioMsg(e, 'No se pudo guardar la tarjeta en KarloPay.'),
      );
    }
  }

  /// Elimina una tarjeta guardada del Phone Wallet (requiere OTP activo en memoria).
  Future<void> deleteSavedCard(int savedCardId) async {
    if (isNativeMobile) {
      await _invokeNativeWithRetry<dynamic>('deleteSavedCard', {
        'savedCardId': savedCardId,
      });
      return;
    }

    if (_webOtpSessionToken == null || _webOtpSessionToken!.isEmpty) {
      throw const KarloPaySdkException(
        code: 'ConfigurationError',
        message: 'No hay sesión OTP activa para eliminar la tarjeta.',
      );
    }
    try {
      final response = await _backendDio.post('checkout/wallet/delete-card', data: {
        'savedCardId': savedCardId,
        'otpSessionToken': _webOtpSessionToken,
      });
      final data = _decodeBackendMap(response.data);
      if (data['success'] != true) {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: data['message']?.toString() ?? 'No se pudo eliminar la tarjeta.',
        );
      }
    } on DioException catch (e) {
      throw KarloPaySdkException(
        code: 'ApiError',
        message: _extractDioMsg(e, 'Error al eliminar la tarjeta guardada.'),
      );
    }
  }

  /// Ejecuta el cobro con tarjeta guardada y concilia la orden en el backend de Roberto (`centro`).
  ///
  /// - En **Android (.aar) e iOS (nativo)**: ejecuta `getOrderDetail` → `precalculateForSavedCard`
  ///   → `chargeWithSavedCard` directamente en el SDK móvil y luego verifica/concilia con
  ///   `POST /api/checkout/reconcile-sdk`.
  /// - En **Web**: ejecuta el mismo flujo a través de `POST /api/checkout/process-saved`.
  Future<Map<String, dynamic>> chargeSavedCardAndReconcile({
    required String checkoutToken,
    int? karloOrderId,
    String? orderNumber,
    required int savedCardId,
    required String methodPayment,
    required String formatPayment,
    required String bankFees,
    required String cardHolder,
    required String securityCode,
  }) async {
    final cleanCvv = securityCode.replaceAll(RegExp(r'\D'), '');
    if (cleanCvv.length < 3) {
      throw const KarloPaySdkException(
        code: 'ValidationError',
        message: 'El código CVV es obligatorio para procesar el cobro.',
      );
    }

    if (isNativeMobile) {
      // 1. Resolver el orderId en KarloPay si no vino directo en la respuesta de inscripción
      int? targetOrderId = karloOrderId;
      if (targetOrderId == null || targetOrderId <= 0) {
        try {
          final sessResp = await _backendDio.get('checkout/session/$checkoutToken');
          final sessMap = _decodeBackendMap(sessResp.data);
          final rawId = sessMap['data'] is Map ? sessMap['data']['karlopay_order_id'] : null;
          targetOrderId = int.tryParse(rawId?.toString() ?? '');
        } catch (_) {}
      }

      // 2. Cargar contexto de la orden en el SDK móvil y verificar `canPay`
      final detailRaw = await _invokeNativeWithRetry<dynamic>('getOrderDetail', {
        if (targetOrderId != null && targetOrderId > 0) 'orderId': targetOrderId,
        if ((targetOrderId == null || targetOrderId <= 0) &&
            orderNumber != null &&
            orderNumber.isNotEmpty)
          'numberOfOrder': orderNumber,
      });
      final detail = Map<String, dynamic>.from(detailRaw as Map);
      if (detail['canPay'] == false) {
        throw KarloPaySdkException(
          code: 'ValidationError',
          message: 'La orden #${detail['numberOfOrder']} no está en estado pagable (${detail['status']}).',
        );
      }

      // 3. Precalcular planes de pago para la tarjeta guardada
      final plansRaw = await _invokeNativeWithRetry<dynamic>('precalculateForSavedCard', {
        'methodPayment': methodPayment,
        'formatPayment': formatPayment,
        'bankFees': bankFees,
      });
      final plans = (plansRaw as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          const [];
      if (plans.isEmpty || (plans.first['tokenPayment']?.toString().isEmpty ?? true)) {
        throw const KarloPaySdkException(
          code: 'ApiError',
          message: 'No se obtuvieron planes de pago para esta tarjeta.',
        );
      }
      final tokenPayment = plans.first['tokenPayment'].toString();

      // 4. Cobrar con tarjeta guardada en el SDK (.aar Android / iOS nativo)
      Map<String, dynamic> outcome;
      try {
        final outcomeRaw = await _invokeNativeWithRetry<dynamic>(
          'chargeWithSavedCard',
          {
            'savedCardId': savedCardId,
            'tokenPayment': tokenPayment,
            'cardHolder': cardHolder,
            'securityCode': cleanCvv,
          },
        );
        outcome = Map<String, dynamic>.from(outcomeRaw as Map);
      } catch (sdkErr) {
        final errLower = sdkErr.toString().toLowerCase();
        final isTimeoutOrNetwork = errLower.contains('timeout') ||
            errLower.contains('socket') ||
            (sdkErr is KarloPaySdkException &&
                (sdkErr.code == 'NetworkError' ||
                    sdkErr.code == 'UnknownError'));
        if (isTimeoutOrNetwork) {
          final recovered = await _tryReconcileAfterSdkTimeout(
            checkoutToken: checkoutToken,
            orderId: targetOrderId,
          );
          if (recovered != null) {
            return recovered;
          }
          throw const KarloPaySdkException(
            code: 'NetworkError',
            message:
                'KarloPay tardó demasiado en responder y no se confirmó el cargo. Revisa tu conexión e intenta nuevamente.',
          );
        }
        rethrow;
      }
      final type = outcome['type']?.toString();

      if (type == 'requires3DS') {
        throw const KarloPaySdkException(
          code: 'Requires3DS',
          message: 'Tu banco solicitó verificación 3D Secure para esta tarjeta. Usa otra tarjeta o completa la validación.',
        );
      }

      final result = outcome['result'] is Map
          ? Map<String, dynamic>.from(outcome['result'] as Map)
          : <String, dynamic>{};
      final status = (result['status']?.toString() ?? '').toLowerCase();
      if (status != 'success') {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: result['messageError']?.toString() ?? 'El banco rechazó el cargo.',
        );
      }

      final paymentId = result['paymentId'];
      final authCode = result['authorizationCode']?.toString();

      // 5. Conciliar el pago confirmado con el backend de Roberto (`centro`)
      final recResp = await _backendDio.post('checkout/reconcile-sdk', data: {
        'token': checkoutToken,
        'paymentId': paymentId,
        'authorizationCode': authCode,
      });
      final recData = _decodeBackendMap(recResp.data);
      if (recData['success'] != true) {
        throw KarloPaySdkException(
          code: 'ApiError',
          message: recData['message']?.toString() ?? 'Pago aprobado, pero pendiente de conciliar.',
        );
      }
      return recData['data'] is Map
          ? Map<String, dynamic>.from(recData['data'] as Map)
          : {
              'payment_id': paymentId,
              'authorization_code': authCode,
            };
    }

    // Ruta Web (sin CORS)
    if (_webOtpSessionToken == null || _webOtpSessionToken!.isEmpty) {
      throw const KarloPaySdkException(
        code: 'ConfigurationError',
        message: 'Tu sesión OTP de WhatsApp expiró. Vuelve a validar tu código.',
      );
    }
    try {
      final response = await _backendDio.post('checkout/process-saved', data: {
        'token': checkoutToken,
        'savedCardId': savedCardId,
        'otpSessionToken': _webOtpSessionToken,
        'cardHolder': cardHolder,
        'securityCode': cleanCvv,
        'methodPayment': methodPayment,
        'formatPayment': formatPayment,
        'bankFees': bankFees,
      });
      final data = _decodeBackendMap(response.data);
      if (data['success'] != true) {
        throw KarloPaySdkException(
          code: data['requires_3ds'] == true ? 'Requires3DS' : 'ApiError',
          message: data['message']?.toString() ?? 'No se pudo completar el cobro.',
        );
      }
      return data['data'] is Map
          ? Map<String, dynamic>.from(data['data'] as Map)
          : <String, dynamic>{};
    } on DioException catch (e) {
      throw KarloPaySdkException(
        code: 'ApiError',
        message: _extractDioMsg(e, 'Error al procesar el cobro con tarjeta guardada.'),
      );
    }
  }

  /// Cuando el cliente Ktor/OkHttp interno del `.aar` corta a los 10 s (`Socket timeout has expired`)
  /// pero KarloPay Staging termina de aprobar el cargo 1–8 s después en el servidor,
  /// consulta `POST /api/checkout/reconcile-sdk` (que verifica `orders/detail` → `lastPayment.paymentId` → `payments/{id}/status`)
  /// para conciliar la inscripción sin mostrar error ni provocar cobros duplicados.
  Future<Map<String, dynamic>?> _tryReconcileAfterSdkTimeout({
    required String checkoutToken,
    int? orderId,
  }) async {
    const delaysMs = [1500, 2500, 3000, 3000];
    for (final waitMs in delaysMs) {
      await Future<void>.delayed(Duration(milliseconds: waitMs));
      try {
        final recResp = await _backendDio.post(
          'checkout/reconcile-sdk',
          data: {
            'token': checkoutToken,
            if (orderId != null && orderId > 0) 'orderId': orderId,
          },
        );
        final recData = _decodeBackendMap(recResp.data);
        if (recData['success'] == true) {
          return recData['data'] is Map
              ? Map<String, dynamic>.from(recData['data'] as Map)
              : <String, dynamic>{'reconciled_after_timeout': true};
        }
      } catch (_) {
        // Seguir reintentando mientras KarloPay termina de confirmar el cargo
      }
    }
    return null;
  }

  void clearWalletOtpSession() {
    _webOtpSessionToken = null;
    _webOtpPurpose = null;
  }

  KarloPaySdkException _mapPlatformException(PlatformException e) {
    final details = e.details is Map ? Map<String, dynamic>.from(e.details as Map) : null;
    return KarloPaySdkException(
      code: e.code,
      message: e.message ?? 'Error en KarloPay SDK (${e.code})',
      httpCode: details?['httpCode'] as int?,
      requestId: details?['requestId']?.toString(),
    );
  }

  Map<String, dynamic> _decodeBackendMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return <String, dynamic>{};
  }

  String _extractDioMsg(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    if (data is String && data.isNotEmpty) {
      try {
        final parsed = jsonDecode(data);
        if (parsed is Map && parsed['message'] != null) {
          return parsed['message'].toString();
        }
      } catch (_) {}
    }
    return e.message ?? fallback;
  }
}
