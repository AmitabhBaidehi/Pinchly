import 'package:flutter/material.dart';

class DeleteConfirmDialog extends StatelessWidget {
  final String title;

  const DeleteConfirmDialog({
    required this.title,
    super.key,
  });

  static Future<bool> show(BuildContext context, {required String title}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => DeleteConfirmDialog(title: title),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete Note'),
      content: Text('Are you sure you want to delete "$title"? This action cannot be undone.'),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
