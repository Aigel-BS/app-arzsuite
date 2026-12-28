import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/providers/global_providers.dart';
import '../models/clinic_model.dart';

/// Favoritos de Clínicas Deportivas (aislado de `favoriteActivityIdsProvider`).
final favoriteClinicIdsProvider =
    StateNotifierProvider<FavoriteClinicsNotifier, Set<int>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return FavoriteClinicsNotifier(prefs);
});

class FavoriteClinicsNotifier extends StateNotifier<Set<int>> {
  final SharedPreferences _prefs;
  static const _prefsKey = 'favorite_clinic_ids_v1';

  FavoriteClinicsNotifier(this._prefs) : super(_load(_prefs));

  static Set<int> _load(SharedPreferences prefs) {
    final list = prefs.getStringList(_prefsKey) ?? const [];
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  void toggle(int clinicId) {
    final next = Set<int>.from(state);
    if (!next.remove(clinicId)) {
      next.add(clinicId);
    }
    state = next;
    _prefs.setStringList(
      _prefsKey,
      next.map((e) => e.toString()).toList(),
    );
  }
}

/// Estado reactivo y aislado del catálogo de Clínicas Deportivas (`GET /api/arzsuite/clinicas`).
final clinicsProvider = StateNotifierProvider.autoDispose<ClinicsNotifier,
    AsyncValue<List<ClinicModel>>>((ref) {
  final apiClient = ref.watch(apiClientNotifierProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return ClinicsNotifier(apiClient, prefs);
});

class ClinicsNotifier extends StateNotifier<AsyncValue<List<ClinicModel>>> {
  final dynamic _apiClient;
  final SharedPreferences _prefs;
  static const _cacheKey = 'cache_clinics_json_v1';

  ClinicsNotifier(this._apiClient, this._prefs) : super(_loadCached(_prefs)) {
    fetchClinics(isBackgroundRefresh: state.hasValue && state.value != null);
  }

  static AsyncValue<List<ClinicModel>> _loadCached(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> data = jsonDecode(raw);
        final list = data
            .map((e) => ClinicModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return AsyncValue.data(list);
      }
    } catch (_) {}
    return const AsyncValue.loading();
  }

  Future<void> fetchClinics({bool isBackgroundRefresh = false}) async {
    if (!isBackgroundRefresh && !(state.hasValue && state.value != null)) {
      state = const AsyncValue.loading();
    }
    if (_apiClient.token == null || _apiClient.token!.isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }

    try {
      final response = await _apiClient.dio.get(ApiEndpoints.clinicsList);
      var responseData = response.data;
      if (responseData is String) {
        responseData = jsonDecode(responseData);
      }

      if (responseData is Map && responseData['success'] == true) {
        final List<dynamic> data = (responseData['data'] as List?) ?? const [];
        _prefs.setString(_cacheKey, jsonEncode(data));
        final clinics = data
            .map((e) => ClinicModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        state = AsyncValue.data(clinics);
      } else if (!(state.hasValue && state.value != null)) {
        state = AsyncError(
          (responseData is Map ? responseData['message'] : null) ??
              'No se pudieron cargar las clínicas',
          StackTrace.current,
        );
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

  Future<ClinicCouponValidation> validateCoupon({
    required int clinicId,
    required String couponCode,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.clinicValidateCoupon,
        data: {
          'clinic_id': clinicId,
          'coupon_code': couponCode.trim(),
        },
      );
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data is Map && data['success'] == true && data['data'] is Map) {
        return ClinicCouponValidation.fromJson(
          Map<String, dynamic>.from(data['data'] as Map),
        );
      }
      throw Exception(
        (data is Map ? data['message'] : null) ?? 'Cupón inválido',
      );
    } catch (e) {
      throw Exception(
        _extractDioErrorMessage(e, 'No se pudo validar el cupón.'),
      );
    }
  }

  Future<Map<String, dynamic>> inscribirClinica({
    required int clinicId,
    required List<Map<String, dynamic>> students,
    String paymentMode = 'card',
    String? email,
    String? phone,
    bool refreshCatalog = false,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.clinicEnroll,
        data: {
          'clinic_id': clinicId,
          'students': students,
          'payment_mode': paymentMode,
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        },
      );
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data is! Map || data['success'] != true) {
        throw Exception(
          (data is Map ? data['message'] : null) ??
              'No se pudo registrar la inscripción a la clínica.',
        );
      }
      if (refreshCatalog) {
        await fetchClinics(isBackgroundRefresh: true);
      }
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return {};
    } catch (e) {
      throw Exception(
        _extractDioErrorMessage(
          e,
          'No se pudo completar la inscripción a la clínica.',
        ),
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
      });
      var data = response.data;
      if (data is String) data = jsonDecode(data);
      if (data is! Map || data['success'] != true) {
        throw Exception(
          (data is Map ? data['message'] : null) ??
              'No se pudo procesar el cobro con KarloPay.',
        );
      }
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return {};
    } catch (e) {
      throw Exception(
        _extractDioErrorMessage(e, 'No se pudo procesar el cobro con KarloPay.'),
      );
    }
  }
}
