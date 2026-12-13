import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/providers/global_providers.dart';
import '../models/family_agenda_item.dart';

const _agendaCacheKey = 'cache_family_agenda_json_v1';

final familyAgendaProvider = FutureProvider.autoDispose<List<FamilyAgendaItem>>((ref) async {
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
        final res = await apiClient.dio.get('arzsuite/actividades/agenda-familiar');
        var resData = res.data;
        if (resData is String) resData = jsonDecode(resData);
        if (resData['success'] == true) {
          final newJson = jsonEncode(resData['data']);
          if (newJson != cachedRaw) {
            await prefs.setString(_agendaCacheKey, newJson);
            ref.invalidateSelf();
          }
        }
      } catch (_) {}
    });
    try {
      final List<dynamic> data = jsonDecode(cachedRaw);
      return data.map((e) => FamilyAgendaItem.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {}
  }

  try {
    final response = await apiClient.dio.get('arzsuite/actividades/agenda-familiar');
    var responseData = response.data;
    if (responseData is String) {
      responseData = jsonDecode(responseData);
    }
    
    if (responseData['success'] == true) {
      final List<dynamic> data = responseData['data'];
      await prefs.setString(_agendaCacheKey, jsonEncode(data));
      return data.map((e) => FamilyAgendaItem.fromJson(e as Map<String, dynamic>)).toList();
    } else {
      throw Exception(responseData['message'] ?? 'Error fetching agenda');
    }
  } catch (e) {
    return [];
  }
});
