class Word {
  final int? id;
  final int topicId;
  final String english;
  final String vietnamese;
  final int level;
  final int? nextReviewAt;

  Word({
    this.id,
    required this.topicId,
    required this.english,
    required this.vietnamese,
    this.level = 0,
    this.nextReviewAt,
  });

  factory Word.fromMap(Map<String, dynamic> map) {
    return Word(
      id: map['id'] as int?,
      topicId: map['topic_id'] as int,
      english: map['english'] as String,
      vietnamese: map['vietnamese'] as String,
      level: map['level'] as int? ?? 0,
      nextReviewAt: map['next_review_at'] as int?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'topic_id': topicId,
      'english': english,
      'vietnamese': vietnamese,
      'level': level,
      'next_review_at': nextReviewAt,
    };
  }

  Word copyWith({
    int? id,
    int? topicId,
    String? english,
    String? vietnamese,
    int? level,
    int? nextReviewAt,
  }) {
    return Word(
      id: id ?? this.id,
      topicId: topicId ?? this.topicId,
      english: english ?? this.english,
      vietnamese: vietnamese ?? this.vietnamese,
      level: level ?? this.level,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
    );
  }
}
