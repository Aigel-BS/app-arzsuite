import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/providers/auth_provider.dart';
import '../models/socio_notification_model.dart';

class SocioNotificationsState {
  final List<SocioNotificationModel> notifications;
  final int unreadCount;
  final bool isLoading;
  final String? errorMessage;

  const SocioNotificationsState({
    this.notifications = const [],
    this.unreadCount = 0,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get hasUnread => unreadCount > 0;

  SocioNotificationsState copyWith({
    List<SocioNotificationModel>? notifications,
    int? unreadCount,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SocioNotificationsState(
      notifications: notifications ?? this.notifications,
      unreadCount: unreadCount ?? this.unreadCount,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final socioNotificationsProvider = StateNotifierProvider.autoDispose<
    SocioNotificationsNotifier, SocioNotificationsState>((ref) {
  final apiClient = ref.watch(apiClientNotifierProvider);
  final member = ref.watch(authProvider);
  return SocioNotificationsNotifier(apiClient, isAuthenticated: member != null);
});

class SocioNotificationsNotifier
    extends StateNotifier<SocioNotificationsState> {
  final dynamic _apiClient;
  final bool isAuthenticated;

  SocioNotificationsNotifier(this._apiClient, {required this.isAuthenticated})
      : super(const SocioNotificationsState()) {
    if (isAuthenticated) {
      fetchNotifications();
    }
  }

  Future<void> fetchNotifications({bool silent = false}) async {
    if (_apiClient.token == null || _apiClient.token!.toString().isEmpty) {
      state = const SocioNotificationsState();
      return;
    }

    if (!silent) {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      final response =
          await _apiClient.dio.get(ApiEndpoints.socioNotifications);
      dynamic responseData = response.data;
      if (responseData is String) {
        responseData = jsonDecode(responseData);
      }

      if (responseData is Map && responseData['success'] == true) {
        final data = responseData['data'] is Map
            ? Map<String, dynamic>.from(responseData['data'] as Map)
            : <String, dynamic>{};
        final rawList = (data['notifications'] as List?) ?? const [];
        final parsed = rawList
            .whereType<Map>()
            .map((e) => SocioNotificationModel.fromJson(
                Map<String, dynamic>.from(e)))
            .toList();
        final serverUnread = int.tryParse(data['unread_count']?.toString() ?? '');
        final computedUnread =
            parsed.where((n) => n.isReceivedUnread).length;

        state = state.copyWith(
          notifications: parsed,
          unreadCount: serverUnread ?? computedUnread,
          isLoading: false,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: responseData is Map
              ? responseData['message']?.toString()
              : 'No se pudieron cargar las notificaciones',
        );
      }
    } catch (_) {
      // Mientras el módulo de envío push se habilita o si no hay red,
      // mantenemos estado limpio sin avisos falsos ni badge activo por error.
      state = state.copyWith(
        isLoading: false,
        clearError: true,
      );
    }
  }

  Future<void> markAsRead(int notificationId) async {
    final idx = state.notifications.indexWhere((n) => n.id == notificationId);
    if (idx == -1) return;

    final target = state.notifications[idx];
    if (target.isRead) return;

    final now = DateTime.now();
    final updatedList = [...state.notifications];
    updatedList[idx] = target.copyWith(
      estatus: SocioNotificationStatus.leido,
      readAt: now,
    );
    final nextUnread =
        updatedList.where((n) => n.isReceivedUnread).length;

    state = state.copyWith(
      notifications: updatedList,
      unreadCount: nextUnread,
    );

    try {
      final endpoint = ApiEndpoints.socioNotificationMarkRead
          .replaceAll('{id}', notificationId.toString());
      await _apiClient.dio.post(endpoint);
    } catch (_) {
      await fetchNotifications(silent: true);
    }
  }

  Future<void> markAllAsRead() async {
    if (!state.hasUnread) return;

    final now = DateTime.now();
    final updatedList = state.notifications
        .map((n) => n.isRead
            ? n
            : n.copyWith(
                estatus: SocioNotificationStatus.leido,
                readAt: now,
              ))
        .toList();

    state = state.copyWith(
      notifications: updatedList,
      unreadCount: 0,
    );

    try {
      await _apiClient.dio.post(ApiEndpoints.socioNotificationsMarkAllRead);
    } catch (_) {
      await fetchNotifications(silent: true);
    }
  }
}
