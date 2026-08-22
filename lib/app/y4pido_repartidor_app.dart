import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ui/routeqo_theme.dart';
import '../core/widgets/app_toast.dart';
import '../features/auth/domain/entities/app_role.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/viewmodels/auth_viewmodel.dart';
import '../features/deliveries/presentation/pages/courier_shell_page.dart';
import '../features/notifications/data/notification_device_service.dart';
import '../features/notifications/data/remote_message_notification_mapper.dart';
import '../features/notifications/presentation/viewmodels/notification_center_viewmodel.dart';

class Y4PidoRepartidorApp extends StatelessWidget {
  const Y4PidoRepartidorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'routeqo Repartidor',
      theme: RouteqoTheme.light(),
      darkTheme: RouteqoTheme.dark(),
      themeMode: ThemeMode.system,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<String?>(
      authViewModelProvider.select((state) => state.user?.email),
      (previous, next) {
        if (previous == next) return;
        ref.read(notificationCenterProvider.notifier).clear();
      },
    );

    ref.listen(foregroundNotificationProvider, (previous, next) {
      next.whenData((message) {
        if (!ref.read(authViewModelProvider).isAuthenticated) return;

        final notification = appNotificationFromRemoteMessage(message);
        if (notification == null) return;
        ref.read(notificationCenterProvider.notifier).add(notification);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          AppToast.show(
            context,
            title: notification.title,
            message: notification.body,
            duration: const Duration(seconds: 5),
          );
        });
      });
    });

    final authState = ref.watch(authViewModelProvider);
    final user = authState.user;

    if (authState.isInitializing) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            key: ValueKey('auth_session_loading'),
          ),
        ),
      );
    }

    if (!authState.isAuthenticated || user == null) {
      return const LoginPage();
    }

    if (user.role != AppRole.courier) {
      return const _RoleMismatchPage();
    }

    return const CourierShellPage();
  }
}

class _RoleMismatchPage extends ConsumerWidget {
  const _RoleMismatchPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Acceso no disponible')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.no_accounts_outlined,
                        color: theme.colorScheme.primary,
                        size: 36,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Cuenta sin rol repartidor',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Inicia sesión con una cuenta habilitada para entregas.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
                          ref.read(authViewModelProvider.notifier).logout();
                        },
                        child: const Text('Volver al login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
