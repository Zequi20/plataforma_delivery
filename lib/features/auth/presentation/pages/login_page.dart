import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/routeqo_theme.dart';
import '../../../../core/widgets/generic_error_dialog.dart';
import '../../../../core/widgets/routeqo_brand.dart';
import '../../domain/entities/app_role.dart';
import '../viewmodels/auth_viewmodel.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isShowingErrorDialog = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<AuthState>(
      authViewModelProvider,
      _onAuthStateChanged,
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu email.';
    if (!v.contains('@')) return 'Email inválido.';
    return null;
  }

  String? _validatePassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Ingresa tu contraseña.';
    if (v.length < 8) return 'Mínimo 8 caracteres.';
    return null;
  }

  Future<void> _submit() async {
    final formState = _formKey.currentState;
    if (formState == null) return;
    if (!formState.validate()) return;

    await ref
        .read(authViewModelProvider.notifier)
        .login(
          email: _emailController.text,
          password: _passwordController.text,
          role: AppRole.courier,
        );
  }

  void _onAuthStateChanged(AuthState? previous, AuthState next) {
    final nextError = next.errorMessage;
    if (nextError == null) return;
    if (nextError == previous?.errorMessage) return;
    if (_isShowingErrorDialog) return;

    _isShowingErrorDialog = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted) return;
        await showGenericErrorDialog(
          context,
          title: 'Error',
          details: nextError,
        );
      } finally {
        _isShowingErrorDialog = false;
      }

      if (!mounted) return;
      ref.read(authViewModelProvider.notifier).clearError();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authViewModelProvider);
    final isSubmitting = authState.isSubmitting;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Iniciar sesión')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxHeight < 640;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isCompact)
                        const _CompactHero()
                      else
                        const _HeroBanner(),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Iniciar sesión',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Ingresá con tu cuenta de repartidor para continuar.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 20),
                                TextFormField(
                                  key: const ValueKey('login_email'),
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    hintText: 'tu@email.com',
                                  ),
                                  validator: _validateEmail,
                                  enabled: !isSubmitting,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  key: const ValueKey('login_password'),
                                  controller: _passwordController,
                                  obscureText: true,
                                  autofillHints: const [AutofillHints.password],
                                  decoration: const InputDecoration(
                                    labelText: 'Contraseña',
                                    hintText: '••••••••',
                                  ),
                                  validator: _validatePassword,
                                  enabled: !isSubmitting,
                                  onFieldSubmitted: (_) => _submit(),
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  key: const ValueKey('login_button'),
                                  onPressed: isSubmitting ? null : _submit,
                                  child: isSubmitting
                                      ? SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  scheme.onPrimary,
                                                ),
                                          ),
                                        )
                                      : const Text('Entrar'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CompactHero extends StatelessWidget {
  const _CompactHero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: RouteqoColors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: RouteqoColors.darkBorderSoft),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const RouteqoBrandLockup(
              suffix: 'Repartidor',
              markSize: 32,
              framedMark: false,
              foregroundColor: RouteqoColors.paper,
            ),
            const SizedBox(height: 10),
            Text(
              'Tu turno de entregas, claro y en vivo',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: RouteqoColors.darkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: RouteqoColors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: RouteqoColors.darkBorderSoft),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const RouteqoBrandLockup(
              suffix: 'Repartidor',
              markSize: 42,
              framedMark: false,
              foregroundColor: RouteqoColors.paper,
            ),
            const SizedBox(height: 14),
            Text(
              'Portal repartidor',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: RouteqoColors.paper,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Aceptá pedidos, avanzá estados y mantené tu ubicación actualizada.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: RouteqoColors.darkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
