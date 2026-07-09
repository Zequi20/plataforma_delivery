import 'package:flutter/material.dart';

Future<void> showGenericErrorDialog(
  BuildContext context, {
  required String details,
  String title = 'Error',
  String acceptLabel = 'Aceptar',
}) {
  final normalizedDetails = details.trim().isEmpty
      ? 'Ocurrió un error inesperado.'
      : details.trim();

  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(normalizedDetails),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(acceptLabel),
          ),
        ],
      );
    },
  );
}
