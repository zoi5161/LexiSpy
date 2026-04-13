class Topic {
  final int? id;
  final String name;
  final String nameVi;
  final int orderIndex;
  final bool isCompleted;
  final int? bestTimeSeconds;
  final int totalStackCount;
  final int wordCount;
  final int? pendingWordsDone; // null = không có session đang dở

  Topic({
    this.id,
    required this.name,
    required this.nameVi,
    required this.orderIndex,
    this.isCompleted = false,
    this.bestTimeSeconds,
    this.totalStackCount = 0,
    this.wordCount = 0,
    this.pendingWordsDone,
  });

  factory Topic.fromMap(Map<String, dynamic> map) {
    return Topic(
      id: map['id'] as int?,
      name: map['name'] as String,
      nameVi: map['name_vi'] as String,
      orderIndex: map['order_index'] as int,
      isCompleted: (map['is_completed'] as int) == 1,
      bestTimeSeconds: map['best_time_seconds'] as int?,
      totalStackCount: map['total_stack_count'] as int? ?? 0,
      wordCount: map['word_count'] as int? ?? 0,
      pendingWordsDone: map['pending_words_done'] as int?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'name_vi': nameVi,
      'order_index': orderIndex,
      'is_completed': isCompleted ? 1 : 0,
      'best_time_seconds': bestTimeSeconds,
      'total_stack_count': totalStackCount,
    };
  }

  Topic copyWith({
    int? id,
    String? name,
    String? nameVi,
    int? orderIndex,
    bool? isCompleted,
    int? bestTimeSeconds,
    int? totalStackCount,
    int? wordCount,
    int? pendingWordsDone,
  }) {
    return Topic(
      id: id ?? this.id,
      name: name ?? this.name,
      nameVi: nameVi ?? this.nameVi,
      orderIndex: orderIndex ?? this.orderIndex,
      isCompleted: isCompleted ?? this.isCompleted,
      bestTimeSeconds: bestTimeSeconds ?? this.bestTimeSeconds,
      totalStackCount: totalStackCount ?? this.totalStackCount,
      wordCount: wordCount ?? this.wordCount,
      pendingWordsDone: pendingWordsDone ?? this.pendingWordsDone,
    );
  }
}
