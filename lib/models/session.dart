class Session {
  final int? id;
  final int topicId;
  final int startedAt;
  final int? finishedAt;
  final int? durationSeconds;
  final int wordsStudied;
  final int stackCount;

  Session({
    this.id,
    required this.topicId,
    required this.startedAt,
    this.finishedAt,
    this.durationSeconds,
    this.wordsStudied = 0,
    this.stackCount = 0,
  });

  factory Session.fromMap(Map<String, dynamic> map) {
    return Session(
      id: map['id'] as int?,
      topicId: map['topic_id'] as int,
      startedAt: map['started_at'] as int,
      finishedAt: map['finished_at'] as int?,
      durationSeconds: map['duration_seconds'] as int?,
      wordsStudied: map['words_studied'] as int? ?? 0,
      stackCount: map['stack_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'topic_id': topicId,
      'started_at': startedAt,
      'finished_at': finishedAt,
      'duration_seconds': durationSeconds,
      'words_studied': wordsStudied,
      'stack_count': stackCount,
    };
  }
}
