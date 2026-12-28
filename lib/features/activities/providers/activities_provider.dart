import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/providers/global_providers.dart';
import '../models/activity_model.dart';

/// IDs de actividades marcadas como favoritas por el socio (corazón en mosaicos 3.1 y detalle 3.3 / 3.7).
final favoriteActivityIdsProvider =
    StateNotifierProvider<FavoriteActivitiesNotifier, Set<int>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return FavoriteActivitiesNotifier(prefs);
});

class FavoriteActivitiesNotifier extends StateNotifier<Set<int>> {
  final SharedPreferences _prefs;
  static const _prefsKey = 'favorite_activity_ids_v1';

  FavoriteActivitiesNotifier(this._prefs) : super(_load(_prefs));

  static Set<int> _load(SharedPreferences prefs) {
    final list = prefs.getStringList(_prefsKey) ?? const [];
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  void toggle(int activityId) {
    final next = Set<int>.from(state);
    if (!next.remove(activityId)) {
      next.add(activityId);
    }
    state = next;
    _prefs.setStringList(
      _prefsKey,
      next.map((e) => e.toString()).toList(),
    );
  }
}

final activitiesProvider = StateNotifierProvider.autoDispose<ActivitiesNotifier, AsyncValue<List<ActivityModel>>>((ref) {
  final apiClient = ref.watch(apiClientNotifierProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return ActivitiesNotifier(apiClient, prefs);
});

class ActivitiesNotifier extends StateNotifier<AsyncValue<List<ActivityModel>>> {
  final dynamic _apiClient;
  final SharedPreferences _prefs;
  static const _cacheKey = 'cache_activities_json_v1';

  ActivitiesNotifier(this._apiClient, this._prefs) : super(_loadCached(_prefs)) {
    fetchActivities(isBackgroundRefresh: state.hasValue && state.value != null);
  }

  static AsyncValue<List<ActivityModel>> _loadCached(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> data = jsonDecode(raw);
        final list = data
            .map((e) => ActivityModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return AsyncValue.data(list);
      }
    } catch (_) {}
    return const AsyncValue.loading();
  }

  Future<void> fetchActivities({bool isBackgroundRefresh = false}) async {
    if (!isBackgroundRefresh && !(state.hasValue && state.value != null)) {
      state = const AsyncValue.loading();
    }
    if (_apiClient.token == null || _apiClient.token!.isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }
    
    try {
      final response = await _apiClient.dio.get('arzsuite/actividades');
      var responseData = response.data;
      if (responseData is String) {
        responseData = jsonDecode(responseData);
      }
      
      if (responseData['success'] == true) {
        final List<dynamic> data = responseData['data'];
        _prefs.setString(_cacheKey, jsonEncode(data));
        final activities = data.map((e) => ActivityModel.fromJson(e as Map<String, dynamic>)).toList();
        state = AsyncValue.data(activities);
      } else if (!(state.hasValue && state.value != null)) {
        state = AsyncError(responseData['message'] ?? 'Error desconocido', StackTrace.current);
      }
    } catch (e, st) {
      if (!(state.hasValue && state.value != null)) {
        state = AsyncError(e, st);
      }
    }
  }

  String _extractDioErrorMessage(Object error, String fallback) {
    if (error is DioException) {
      final respData = error.response?.data;
      if (respData is Map && respData['message'] != null) {
        final msg = respData['message'].toString().trim();
        if (msg.isNotEmpty) return msg;
      }
      if (respData is String && respData.trim().isNotEmpty) {
        try {
          final parsed = jsonDecode(respData);
          if (parsed is Map && parsed['message'] != null) {
            final msg = parsed['message'].toString().trim();
            if (msg.isNotEmpty) return msg;
          }
        } catch (_) {}
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tiempo de espera agotado al conectar con el servidor.';
      }
    }
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    return raw.isNotEmpty ? raw : fallback;
  }

  Future<Map<String, dynamic>?> inscribirActividad(
    int equipoId,
    int? horarioId,
    String beneficiaryName,
    String beneficiarySocioId, {
    String? lugar,
    List<Map<String, dynamic>>? inscritos,
    String? fechaSesion,
    int? planId,
    int? numClases,
    int? vigenciaDias,
    double? montoTotal,
    String? resumenPaquete,
    String? paymentMode,
    bool refreshCatalog = true,
  }) async {
    try {
      final response = await _apiClient.dio.post('arzsuite/actividades/inscribir', data: {
        'equipo_id': equipoId,
        'horario_id': horarioId,
        'beneficiary_name': beneficiaryName,
        'beneficiary_socio_id': beneficiarySocioId,
        if (lugar != null) 'lugar': lugar,
        if (inscritos != null && inscritos.isNotEmpty) 'inscritos': inscritos,
        if (fechaSesion != null) 'fecha_sesion': fechaSesion,
        if (planId != null) 'plan_id': planId,
        if (numClases != null) 'num_clases': numClases,
        if (vigenciaDias != null) 'vigencia_dias': vigenciaDias,
        if (montoTotal != null) 'monto_total': montoTotal,
        if (resumenPaquete != null) 'resumen_paquete': resumenPaquete,
        if (paymentMode != null) 'payment_mode': paymentMode,
      });
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Error desconocido al inscribir');
      }
      if (refreshCatalog) {
        await fetchActivities();
      }
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return null;
    } catch (e) {
      throw Exception(_extractDioErrorMessage(e, 'Error desconocido al inscribir'));
    }
  }

  /// Pre-inicializa en segundo plano la Orden de Venta en NetSuite y el `orderId` en KarloPay
  /// mientras el socio ingresa su OTP / CVV en el paso 4, evitando esa espera al pulsar "Pagar".
  Future<Map<String, dynamic>?> warmUpCheckoutSession(String checkoutToken) async {
    try {
      final response = await _apiClient.dio.get('checkout/session/$checkoutToken');
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data is Map && data['success'] == true && data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>> reagendarSesion({
    required int inscripcionId,
    required int equipoId,
    required int horarioId,
    required String fechaSesion,
    String? lugar,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        'arzsuite/actividades/reagendar-sesion',
        data: {
          'inscripcion_id': inscripcionId,
          'equipo_id': equipoId,
          'horario_id': horarioId,
          'fecha_sesion': fechaSesion,
          if (lugar != null && lugar.trim().isNotEmpty) 'lugar': lugar.trim(),
        },
      );
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data['success'] != true) {
        throw Exception(
          data['message'] ?? 'No se pudo cambiar el horario de tu clase',
        );
      }
      await fetchActivities();
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return {};
    } catch (e) {
      throw Exception(
        _extractDioErrorMessage(e, 'No se pudo cambiar el horario de tu clase'),
      );
    }
  }

  Future<Map<String, dynamic>> procesarPagoKarloPay({
    required String checkoutToken,
    required String cardNumber,
    required String cardHolder,
    required String expirationMonth,
    required String expirationYear,
    required String securityCode,
    String methodPayment = 'credit',
    String? cardToken,
  }) async {
    try {
      final response = await _apiClient.dio.post('checkout/process', data: {
        'token': checkoutToken,
        'cardNumber': cardNumber,
        'cardHolder': cardHolder,
        'expirationMonth': expirationMonth,
        'expirationYear': expirationYear,
        'securityCode': securityCode,
        'methodPayment': methodPayment,
        if (cardToken != null && cardToken.isNotEmpty) 'cardToken': cardToken,
      });
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'No se pudo procesar el cobro con KarloPay');
      }
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return {};
    } catch (e) {
      throw Exception(
        _extractDioErrorMessage(e, 'No se pudo procesar el cobro con KarloPay'),
      );
    }
  }
}
