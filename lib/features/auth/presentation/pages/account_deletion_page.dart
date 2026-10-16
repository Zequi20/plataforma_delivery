import 'package:flutter/material.dart';

import '../../../../core/ui/app_tokens.dart';
import '../widgets/account_links.dart';

/// Account deletion entry point required by Google Play.
///
/// Courier accounts are tied to deliveries and payouts, so the backend only
/// lets an administrator remove them (`DELETE /auth/me` answers 409). This
/// page explains that and opens the web request form instead.
class AccountDeletionPage extends StatelessWidget {
  const AccountDeletionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Eliminar cuenta')),
      body: SafeArea(
        child: ListView(
          padding: AppInsets.listPage,
          children: [
            Card(
              child: Padding(
                padding: AppInsets.card,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.manage_accounts_outlined,
                      size: 40,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Solicitar la baja de tu cuenta',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const _ConsequenceLine(
                      icon: Icons.support_agent_outlined,
                      text:
                          'Las cuentas de repartidor las da de baja el equipo '
                          'de operaciones, porque están asociadas a entregas y '
                          'pagos.',
                    ),
                    const _ConsequenceLine(
                      icon: Icons.delivery_dining_outlined,
                      text:
                          'Antes de pedirla, termina las entregas que tengas '
                          'en curso.',
                    ),
                    const _ConsequenceLine(
                      icon: Icons.lock_outline_rounded,
                      text:
                          'Cuando la baja se complete ya no podrás iniciar '
                          'sesión en esta app.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              key: const ValueKey('request_account_deletion_button'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => openAccountDeletionRequest(context),
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Solicitar eliminación'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsequenceLine extends StatelessWidget {
  const _ConsequenceLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
