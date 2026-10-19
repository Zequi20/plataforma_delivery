import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/problem_details.dart';
import '../../data/repositories/password_reset_repository.dart';
import '../widgets/auth_message_banner.dart';

/// "¿Olvidaste tu contraseña?": asks for the email, then for the 6-digit code
/// sent to it and the new password. Pops `true` once the password changed.
class PasswordResetPage extends ConsumerStatefulWidget {
  const PasswordResetPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  ConsumerState<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends ConsumerState<PasswordResetPage> {
  final GlobalKey<FormState> _emailFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _codeFormKey = GlobalKey<FormState>();
  late final TextEditingController _emailController = TextEditingController(
    text: widget.initialEmail.trim(),
  );
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _repeatPasswordController =
      TextEditingController();
  bool _codeSent = false;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  String? _noticeMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _repeatPasswordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu correo electrónico.';
    if (!v.contains('@')) return 'Ingresa un correo válido.';
    return null;
  }

  String? _validateCode(String? value) {
    if (!RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')) {
      return 'Ingresa los 6 dígitos del código.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if ((value ?? '').length < 8) {
      return 'La contraseña debe tener al menos 8 caracteres.';
    }
    return null;
  }

  String? _validateRepeatPassword(String? value) {
    if (value != _passwordController.text) {
      return 'Las contraseñas no coinciden.';
    }
    return null;
  }

  Future<void> _requestCode({bool isResend = false}) async {
    final formState = _emailFormKey.currentState;
    if (!isResend && (formState == null || !formState.validate())) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _noticeMessage = null;
    });
    try {
      await ref
          .read(passwordResetRepositoryProvider)
          .requestCode(_emailController.text);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _noticeMessage = isResend
            ? 'Te enviamos un código nuevo. El anterior ya no sirve.'
            : 'Si ${_emailController.text.trim()} tiene una cuenta, te '
                  'enviamos un código de 6 dígitos. Revisa también la '
                  'carpeta de spam.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = _resolveError(error, confirming: false));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _confirm() async {
    final formState = _codeFormKey.currentState;
    if (formState == null || !formState.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _noticeMessage = null;
    });
    try {
      await ref
          .read(passwordResetRepositoryProvider)
          .confirm(
            email: _emailController.text,
            code: _codeController.text,
            newPassword: _passwordController.text,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = _resolveError(error, confirming: true);
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  void _changeEmail() {
    setState(() {
      _codeSent = false;
      _errorMessage = null;
      _noticeMessage = null;
      _codeController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorMessage = _errorMessage;
    final noticeMessage = _noticeMessage;

    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar contraseña')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _codeSent
                            ? 'Crea una nueva contraseña'
                            : '¿Olvidaste tu contraseña?',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _codeSent
                            ? 'Ingresa el código que te enviamos por correo. '
                                  'Vence en 30 minutos.'
                            : 'Te enviaremos un código a tu correo para que '
                                  'crees una nueva.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 20),
                      if (noticeMessage != null) ...[
                        AuthMessageBanner(
                          key: const ValueKey('password_reset_notice'),
                          message: noticeMessage,
                          tone: AuthMessageTone.info,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (errorMessage != null) ...[
                        AuthMessageBanner(
                          key: const ValueKey('password_reset_error'),
                          message: errorMessage,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_codeSent)
                        _buildCodeForm(theme)
                      else
                        _buildEmailForm(theme),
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

  Widget _buildEmailForm(ThemeData theme) {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('password_reset_email'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Correo electrónico',
              hintText: 'tu@correo.com',
            ),
            validator: _validateEmail,
            enabled: !_isSubmitting,
            onFieldSubmitted: (_) => _requestCode(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('password_reset_request_button'),
            onPressed: _isSubmitting ? null : _requestCode,
            child: _isSubmitting
                ? _ButtonProgress(color: theme.colorScheme.onPrimary)
                : const Text('Enviar código'),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeForm(ThemeData theme) {
    return Form(
      key: _codeFormKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('password_reset_code'),
              controller: _codeController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: 'Código de 6 dígitos',
                hintText: '123456',
              ),
              validator: _validateCode,
              enabled: !_isSubmitting,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('password_reset_new_password'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Nueva contraseña',
                helperText: 'Al menos 8 caracteres.',
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  onPressed: () => setState(() {
                    _obscurePassword = !_obscurePassword;
                  }),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: _validatePassword,
              enabled: !_isSubmitting,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('password_reset_repeat_password'),
              controller: _repeatPasswordController,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'Repite la nueva contraseña',
              ),
              validator: _validateRepeatPassword,
              enabled: !_isSubmitting,
              onFieldSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('password_reset_confirm_button'),
              onPressed: _isSubmitting ? null : _confirm,
              child: _isSubmitting
                  ? _ButtonProgress(color: theme.colorScheme.onPrimary)
                  : const Text('Cambiar contraseña'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('password_reset_resend_button'),
              onPressed: _isSubmitting
                  ? null
                  : () => _requestCode(isResend: true),
              child: const Text('Reenviar código'),
            ),
            TextButton(
              key: const ValueKey('password_reset_change_email_button'),
              onPressed: _isSubmitting ? null : _changeEmail,
              child: const Text('Usar otro correo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ButtonProgress extends StatelessWidget {
  const _ButtonProgress({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}

String _resolveError(Object error, {required bool confirming}) {
  const fallback = 'No pudimos completar la solicitud. Intenta nuevamente.';
  if (error is! DioException) return fallback;

  final problem = error.problemDetails;
  final statusCode = resolveErrorStatusCode(error, details: problem);
  if (statusCode == null) {
    return 'No pudimos conectarnos. Revisa tu conexión e intenta nuevamente.';
  }
  if (statusCode == 429) {
    return 'Demasiados intentos. Espera unos minutos y vuelve a intentar.';
  }
  if (statusCode >= 500) {
    return 'El servidor de autenticación no responde correctamente.';
  }
  if (statusCode == 400) {
    final title = problem?.title?.trim().toLowerCase();
    if (confirming && title == 'invalid code') {
      return 'El código no es correcto. Revísalo e intenta de nuevo.';
    }
    if (confirming && title == 'code expired') {
      return 'El código venció o ya no es válido. Toca "Reenviar código" para '
          'pedir uno nuevo.';
    }
    final message = problem?.extensions['message'];
    if (message is String && message.trim().isNotEmpty) return message.trim();
    return 'Revisa los datos ingresados.';
  }
  return fallback;
}
