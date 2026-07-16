import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/app_notification.dart';

final notificationCenterProvider =
    NotifierProvider<NotificationCenterViewModel, List<AppNotification>>(
      NotificationCenterViewModel.new,
    );

class NotificationCenterViewModel extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() => const <AppNotification>[];

  void add(AppNotification notification) {
    final notifications = <AppNotification>[
      notification,
      ...state.where((item) => item.id != notification.id),
    ]..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

    state = List<AppNotification>.unmodifiable(notifications);
  }

  void markAsRead(Iterable<String> notificationIds) {
    final ids = notificationIds.toSet();
    if (ids.isEmpty) return;

    var changed = false;
    final notifications = state
        .map((notification) {
          if (notification.isRead || !ids.contains(notification.id)) {
            return notification;
          }
          changed = true;
          return notification.copyWith(isRead: true);
        })
        .toList(growable: false);

    if (changed) state = notifications;
  }

  void markAllAsRead() {
    markAsRead(state.map((notification) => notification.id));
  }

  void clear() {
    if (state.isEmpty) return;
    state = const <AppNotification>[];
  }
}
