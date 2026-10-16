import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/phone_number.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/profile_update.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/auth_message_banner.dart';

/// Name and phone form, opened from Cuenta.
class ProfileFormPage extends ConsumerStatefulWidget {
  const ProfileFormPage({super.key});

  @override
  ConsumerState<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _ProfileFormPageState extends ConsumerState<ProfileFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authViewModelProvider).user;
    _nameController = TextEditingController(text: user?.nickname ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if ((value?.trim().length ?? 0) > 255) {
      return 'El nombre puede tener hasta 255 caracteres.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (!isValidProfilePhone(text)) {
      return 'Ingresa un teléfono válido, por ejemplo 0981 123456.';
    }
    return null;
  }

  ProfileUpdate _changesFrom(AppUser? user) {
    final name = _nameController.text.trim();
    final phone = normalizePhoneNumber(_phoneController.text);
    return ProfileUpdate(
      nickname: name,
      phone: phone,
      includesNickname: name != (user?.nickname?.trim() ?? ''),
      includesPhone: phone != normalizePhoneNumber(user?.phone ?? ''),
    );
  }

  Future<void> _save() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return;

    final update = _changesFrom(ref.read(authViewModelProvider).user);
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authViewModelProvider.notifier).updateProfile(update);
    } on AuthActionException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = error.message;
      });
      return;
    }
    if (!mounted) return;
    if (!update.isEmpty) {
      AppToast.show(
        context,
        message: 'Guardamos tus datos.',
        type: AppToastType.success,
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = ref.watch(
      authViewModelProvider.select((state) => state.user?.email),
    );
    final errorMessage = _errorMessage;

    return Scaffold(
      appBar: AppBar(title: const Text('Tus datos')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppInsets.listPage,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: AppInsets.card,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Usamos tu teléfono para coordinar tus entregas.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        if (errorMessage != null) ...[
                          AuthMessageBanner(
                            key: const ValueKey('profile_error'),
                            message: errorMessage,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        TextFormField(
                          key: const ValueKey('profile_name'),
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          decoration: const InputDecoration(
                            labelText: 'Nombre',
                          ),
                          validator: _validateName,
                          enabled: !_isSaving,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          key: const ValueKey('profile_phone'),
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          decoration: const InputDecoration(
                            labelText: 'Teléfono',
                            hintText: '0981 123456',
                          ),
                          validator: _validatePhone,
                          enabled: !_isSaving,
                          onFieldSubmitted: (_) => _save(),
                        ),
                        if (email != null) ...[
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'Correo electrónico',
                            style: theme.textTheme.labelMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(email, style: theme.textTheme.bodyLarge),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'El correo no se puede cambiar.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xl),
                        FilledButton(
                          key: const ValueKey('profile_save_button'),
                          onPressed: _isSaving ? null : _save,
                          child: _isSaving
                              ? SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                )
                              : const Text('Guardar'),
                        ),
                      ],
                    ),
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
