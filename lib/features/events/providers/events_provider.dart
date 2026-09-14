import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_arzsuite/core/providers/api_client_notifier.dart';
import 'package:app_arzsuite/features/events/models/institutional_event.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

final institutionalEventsProvider = FutureProvider.autoDispose<List<InstitutionalEvent>>((ref) async {
  final apiClient = ref.watch(apiClientNotifierProvider);
  
  try {
    final response = await apiClient.dio.get('arzsuite/eventos-institucionales/carrusel');
    
    if (response.data['success'] == true) {
      final List<dynamic> dataList = response.data['data'] ?? [];
      return dataList.map((json) => InstitutionalEvent.fromJson(json)).toList();
    } else {
      throw Exception(response.data['message'] ?? 'Error al obtener eventos');
    }
  } on DioException catch (e) {
    debugPrint('DioException fetching institutional events: ${e.message}');
    if (e.response?.data != null && e.response?.data is Map) {
      throw Exception(e.response!.data['message'] ?? 'Error de conexión');
    }
    throw Exception('Error de conexión al servidor');
  } catch (e) {
    debugPrint('Exception fetching institutional events: $e');
    throw Exception('Ocurrió un error inesperado');
  }
});

class EventFilters {
  final String? location;
  final DateTime? date;
  final String costFilter; // 'all', 'free', 'paid'

  EventFilters({
    this.location,
    this.date,
    this.costFilter = 'all',
  });

  bool get isActive => location != null || date != null || costFilter != 'all';

  EventFilters copyWith({
    String? location,
    DateTime? date,
    String? costFilter,
    bool clearLocation = false,
    bool clearDate = false,
  }) {
    return EventFilters(
      location: clearLocation ? null : (location ?? this.location),
      date: clearDate ? null : (date ?? this.date),
      costFilter: costFilter ?? this.costFilter,
    );
  }
}

final eventFiltersProvider = StateProvider<EventFilters>((ref) => EventFilters());

final filteredEventsProvider = Provider<AsyncValue<List<InstitutionalEvent>>>((ref) {
  final eventsAsync = ref.watch(institutionalEventsProvider);
  final filters = ref.watch(eventFiltersProvider);

  return eventsAsync.whenData((events) {
    return events.where((event) {
      // 1. Filter by location
      if (filters.location != null && event.locationName != filters.location) {
        return false;
      }

      // 2. Filter by date (matching start date)
      if (filters.date != null && event.startDate != null) {
        try {
          final eventDate = DateTime.parse(event.startDate!);
          if (eventDate.year != filters.date!.year ||
              eventDate.month != filters.date!.month ||
              eventDate.day != filters.date!.day) {
            return false;
          }
        } catch (_) {
          return false;
        }
      }

      // 3. Filter by cost
      if (filters.costFilter == 'free' && event.hasCost) {
        return false;
      }
      if (filters.costFilter == 'paid' && !event.hasCost) {
        return false;
      }

      return true;
    }).toList();
  });
});
