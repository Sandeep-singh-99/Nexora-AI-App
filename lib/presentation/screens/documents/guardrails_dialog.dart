import 'package:flutter/material.dart';

import '../../../domain/entities/document_entity.dart';

class GuardrailsDialog extends StatelessWidget {
  final String filename;
  final String message;
  final List<SensitiveFinding> findings;

  const GuardrailsDialog({
    super.key,
    required this.filename,
    required this.message,
    required this.findings,
  });

  static Future<bool?> show({
    required BuildContext context,
    required String filename,
    required String message,
    required List<SensitiveFinding> findings,
  }) =>
      showDialog<bool>(
        context: context,
        builder: (_) => GuardrailsDialog(
          filename: filename,
          message: message,
          findings: findings,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Sensitive data detected'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(filename, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(message),
          for (final finding in findings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('${finding.category} · ${finding.count} found'),
            ),
          const SizedBox(height: 12),
          const Text('Continuing will upload the original file for indexing.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel upload'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Upload anyway'),
        ),
      ],
    );
  }
}
