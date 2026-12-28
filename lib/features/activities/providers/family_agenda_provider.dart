import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/providers/global_providers.dart';
import '../models/family_agenda_item.dart';

const _agendaCacheKey = 'cache_family_agenda_json_v2';

Future<List<Map<String, dynamic>>> _fetchActivitiesAgendaRaw(Dio dio) async {
  final response = await dio.get('arzsuite/actividades/agenda-familiar');
  var responseData = response.data;
  if (responseData is String) {
    responseData = jsonDecode(responseData);
  }
  if (responseData is Map && responseData['success'] == true) {
    final List<dynamic> data = (responseData['data'] as List?) ?? const [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  throw Exception(
    (responseData is Map ? responseData['message'] : null) ??
        'Error fetching agenda',
  );
}

Future<List<Map<String, dynamic>>> _fetchClinicsAgendaIsolated(Dio dio) async {
  try {
    final response = await dio.get(ApiEndpoints.clinicFamilyAgenda);
    var responseData = response.data;
    if (responseData is String) {
      responseData = jsonDecode(responseData);
    }
    if (responseData is Map && responseData['success'] == true) {
      final List<dynamic> data = (responseData['data'] as List?) ?? const [];
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
  } catch (_) {
    // Aislamiento estricto: cualquier error en clínicas nunca afecta la agenda de Actividades
  }
  return const [];
}

Future<List<Map<String, dynamic>>> _fetchMergedAgendaJson(Dio dio) async {
  final results = await Future.wait<List<Map<String, dynamic>>>([
    _fetchActivitiesAgendaRaw(dio),
    _fetchClinicsAgendaIsolated(dio),
  ]);
  final merged = <Map<String, dynamic>>[
    ...results[0],
    ...results[1],
  ];
  merged.sort((a, b) {
    final ta = int.tryParse(a['timestamp']?.toString() ?? '0') ?? 0;
    final tb = int.tryParse(b['timestamp']?.toString() ?? '0') ?? 0;
    return ta.compareTo(tb);
  });
  return merged;
}

final familyAgendaProvider =
    FutureProvider.autoDispose<List<FamilyAgendaItem>>((ref) async {
  final apiClient = ref.watch(apiClientNotifierProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  if (apiClient.token == null || apiClient.token!.isEmpty) {
    return [];
  }

  // Si hay caché local en SharedPreferences, retornarlo en 0 ms y refrescar en segundo plano
  final cachedRaw = prefs.getString(_agendaCacheKey);
  if (cachedRaw != null && cachedRaw.isNotEmpty) {
    Future.microtask(() async {
      try {
        final merged = await _fetchMergedAgendaJson(apiClient.dio);
        final newJson = jsonEncode(merged);
        if (newJson != cachedRaw) {
          await prefs.setString(_agendaCacheKey, newJson);
          ref.invalidateSelf();
        }
      } catch (_) {}
    });
    try {
      final List<dynamic> data = jsonDecode(cachedRaw);
      return data
          .map((e) => FamilyAgendaItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {}
  }

  try {
    final merged = await _fetchMergedAgendaJson(apiClient.dio);
    await prefs.setString(_agendaCacheKey, jsonEncode(merged));
    return merged.map(FamilyAgendaItem.fromJson).toList();
  } catch (e) {
    return [];
  }
});
