import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/widgets/app_toast.dart';

bool get isPrivacyPolicyConfigured => AppEnv.privacyPolicyUrl.trim().isNotEmpty;

bool get isAccountDeletionConfigured =>
    AppEnv.accountDeletionUrl.trim().isNotEmpty;

Future<void> openPrivacyPolicy(BuildContext context) {
  return _openExternalUrl(
    context,
    AppEnv.privacyPolicyUrl,
    failureMessage: 'No pudimos abrir la política de privacidad.',
  );
}

Future<void> openAccountDeletionRequest(BuildContext context) {
  return _openExternalUrl(
    context,
    AppEnv.accountDeletionUrl,
    failureMessage: 'No pudimos abrir la solicitud de eliminación.',
  );
}

Future<void> _openExternalUrl(
  BuildContext context,
  String url, {
  required String failureMessage,
}) async {
  final uri = Uri.tryParse(url.trim());
  var opened = false;
  if (uri != null && uri.hasScheme) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (opened || !context.mounted) return;
  AppToast.show(context, message: failureMessage, type: AppToastType.error);
}
