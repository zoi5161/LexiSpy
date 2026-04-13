import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/word.dart';

class ReviewProvider extends ChangeNotifier {
  Map<int, int> _levelCounts = {};
  List<Word> _dueWords = [];
  int? _nextReviewAt;
  bool _loading = false;

  Map<int, int> get levelCounts => _levelCounts;
  List<Word> get dueWords => _dueWords;
  int? get nextReviewAt => _nextReviewAt;
  bool get loading => _loading;

  bool get hasDueWords => _dueWords.isNotEmpty;

  Future<void> load() async {
    _loading = true;
    notifyListeners();

    final db = DatabaseHelper.instance;
    _levelCounts = await db.getWordCountByLevel();
    _dueWords = await db.getWordsDueForReview();
    _nextReviewAt = await db.getNextReviewTime();

    _loading = false;
    notifyListeners();
  }

  Future<void> finishReview(List<int> passedWordIds) async {
    await DatabaseHelper.instance.levelUpWords(passedWordIds);
    await load();
  }
}
