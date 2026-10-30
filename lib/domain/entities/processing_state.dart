enum ProcessingState {
  received,
  validatingUrl,
  extractingMetadata,
  retrievingTranscript,
  waitingForUserInput,
  generatingNote,
  saving,
  completed,
  failed,
  cancelled;

  String get displayName {
    switch (this) {
      case ProcessingState.received:
        return 'Received';
      case ProcessingState.validatingUrl:
        return 'Validating URL';
      case ProcessingState.extractingMetadata:
        return 'Extracting metadata';
      case ProcessingState.retrievingTranscript:
        return 'Retrieving transcript';
      case ProcessingState.waitingForUserInput:
        return 'Waiting for input';
      case ProcessingState.generatingNote:
        return 'Generating note';
      case ProcessingState.saving:
        return 'Saving';
      case ProcessingState.completed:
        return 'Completed';
      case ProcessingState.failed:
        return 'Failed';
      case ProcessingState.cancelled:
        return 'Cancelled';
    }
  }
}
