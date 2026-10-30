import 'package:flutter/material.dart';
import '../../../../core/widgets/note_card.dart';
import '../../../../domain/entities/note.dart';

class RecentNotesList extends StatelessWidget {
  final List<Note> notes;
  final ValueChanged<Note>? onNoteTap;

  const RecentNotesList({
    required this.notes,
    this.onNoteTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (notes.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
          child: Column(
            children: <Widget>[
              Icon(
                Icons.note_alt_outlined,
                size: 48,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'No notes saved yet',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Share a video link to NoteLoom or paste a URL above to get started.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: notes.length,
      itemBuilder: (context, index) {
        final note = notes[index];
        return CoreNoteCard(
          note: note,
          onTap: () => onNoteTap?.call(note),
        );
      },
    );
  }
}
