import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/topic.dart';

class TopicProvider extends ChangeNotifier {
  List<Topic> _topics = [];
  bool _loading = false;

  List<Topic> get topics => _topics;
  bool get loading => _loading;

  Future<void> loadTopics() async {
    _loading = true;
    notifyListeners();
    _topics = await DatabaseHelper.instance.getAllTopics();
    _loading = false;
    notifyListeners();
  }

  Future<void> markCompleted(Topic topic, int durationSeconds, int stackCount) async {
    final db = DatabaseHelper.instance;

    final isBestTime = topic.bestTimeSeconds == null ||
        durationSeconds < topic.bestTimeSeconds!;

    final updated = topic.copyWith(
      isCompleted: true,
      bestTimeSeconds: isBestTime ? durationSeconds : topic.bestTimeSeconds,
      totalStackCount: topic.totalStackCount + stackCount,
    );

    await db.updateTopic(updated);
    await db.initWordsAfterLearn(topic.id!);
    await loadTopics();
  }
}
