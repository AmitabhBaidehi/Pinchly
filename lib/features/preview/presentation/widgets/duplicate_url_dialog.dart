import 'package:flutter/material.dart';

enum DuplicateDialogAction {
  openExisting,
  createAnother,
  cancel,
}

class DuplicateUrlDialog extends StatelessWidget {
  final String originalTitle;
  final String normalizedUrl;

  const DuplicateUrlDialog({
    required this.originalTitle,
    required this.normalizedUrl,
    super.key,
  });

  static Future<DuplicateDialogAction?> show(
    BuildContext context, {
    required String originalTitle,
    required String normalizedUrl,
  }) {
    return showDialog<DuplicateDialogAction>(
      context: context,
      barrierDismissible: false,
      builder: (context) => DuplicateUrlDialog(
        originalTitle: originalTitle,
        normalizedUrl: normalizedUrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Duplicate Note Found'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'A note with this URL already exists in your library:',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            originalTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Would you like to open the existing note or create another note?',
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(DuplicateDialogAction.cancel),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(DuplicateDialogAction.createAnother),
          child: const Text('Create Another'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(DuplicateDialogAction.openExisting),
          child: const Text('Open Existing'),
        ),
      ],
    );
  }
}
