import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/services.dart';
import '../models/topic.dart';
import '../models/word.dart';
import '../models/session.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('lexi_spy.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE topics (
        id                INTEGER PRIMARY KEY AUTOINCREMENT,
        name              TEXT NOT NULL,
        name_vi           TEXT NOT NULL,
        order_index       INTEGER NOT NULL,
        is_completed      INTEGER NOT NULL DEFAULT 0,
        best_time_seconds INTEGER,
        total_stack_count INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE words (
        id             INTEGER PRIMARY KEY AUTOINCREMENT,
        topic_id       INTEGER NOT NULL,
        english        TEXT NOT NULL,
        vietnamese     TEXT NOT NULL,
        level          INTEGER NOT NULL DEFAULT 0,
        next_review_at INTEGER,
        FOREIGN KEY (topic_id) REFERENCES topics(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE sessions (
        id               INTEGER PRIMARY KEY AUTOINCREMENT,
        topic_id         INTEGER NOT NULL,
        started_at       INTEGER NOT NULL,
        finished_at      INTEGER,
        duration_seconds INTEGER,
        words_studied    INTEGER NOT NULL DEFAULT 0,
        stack_count      INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (topic_id) REFERENCES topics(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pending_sessions (
        topic_id         INTEGER PRIMARY KEY,
        current_word_id  INTEGER,
        queue_ids        TEXT NOT NULL DEFAULT '[]',
        retry_stack      TEXT NOT NULL DEFAULT '{}',
        stacked_ids      TEXT NOT NULL DEFAULT '[]',
        stack_count      INTEGER NOT NULL DEFAULT 0,
        elapsed_seconds  INTEGER NOT NULL DEFAULT 0,
        started_at       INTEGER NOT NULL,
        words_done       INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.insert('settings', {'key': 'mode', 'value': 'en_vi'});
  }

  // ─── VOCAB SYNC FROM ASSETS ──────────────────────────────────────────────

  /// Đọc tất cả file .txt trong assets/vocab/ và sync vào DB.
  /// File nào đã có (theo tên file) thì bỏ qua.
  Future<void> syncVocabAssets() async {
    final db = await database;

    // Mapping tên file → (name, name_vi, order_index)
    final fileTopicMap = _buildFileTopicMap();

    final assetManifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final vocabFiles = assetManifest
        .listAssets()
        .where((path) => path.startsWith('assets/vocab/') && path.endsWith('.txt'))
        .toList()
      ..sort();

    for (final assetPath in vocabFiles) {
      final fileName = assetPath.split('/').last;

      // Kiểm tra topic đã tồn tại chưa (theo tên file == name field)
      final existing = await db.query(
        'topics',
        where: 'name = ?',
        whereArgs: [fileName],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;

      // Lấy metadata hoặc dùng tên file làm fallback
      final meta = fileTopicMap[fileName];
      final displayName = meta?['name'] ?? fileName.replaceAll('.txt', '');
      final displayNameVi = meta?['name_vi'] ?? displayName;
      final orderIndex = meta?['order_index'] ?? 99;

      // Insert topic — dùng tên file làm key để track đã sync chưa
      final topicId = await db.insert('topics', {
        'name': fileName,
        'name_vi': displayNameVi,
        'order_index': orderIndex,
        'is_completed': 0,
        'total_stack_count': 0,
      });

      // Parse từ vựng từ file
      final content = await rootBundle.loadString(assetPath);
      final words = _parseVocabFile(content, topicId);

      final batch = db.batch();
      for (final word in words) {
        batch.insert('words', word.toMap());
      }
      await batch.commit(noResult: true);
    }
  }

  List<Word> _parseVocabFile(String content, int topicId) {
    final words = <Word>[];
    for (final line in content.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      // Bỏ số thứ tự đầu dòng: "1.word: meaning" hoặc "word: meaning"
      String processed = trimmed;
      final dotMatch = RegExp(r'^\d+\.\s*').firstMatch(trimmed);
      if (dotMatch != null) {
        processed = trimmed.substring(dotMatch.end);
      } else {
        final tabMatch = RegExp(r'^\d+\t').firstMatch(trimmed);
        if (tabMatch != null) {
          processed = trimmed.substring(tabMatch.end);
        }
      }

      if (!processed.contains(':')) continue;

      final colonIdx = processed.indexOf(':');
      final english = processed.substring(0, colonIdx).trim();
      final vietnamese = processed.substring(colonIdx + 1).trim();

      if (english.isEmpty || vietnamese.isEmpty) continue;

      words.add(Word(
        topicId: topicId,
        english: english,
        vietnamese: vietnamese,
      ));
    }
    return words;
  }

  /// Mapping tên file → metadata hiển thị
  Map<String, Map<String, dynamic>> _buildFileTopicMap() {
    return {
      'topic_01_ancient_boats.txt': {'name_vi': 'Khảo cổ tàu cổ đại', 'order_index': 1},
      'topic_02_airports.txt': {'name_vi': 'Sân bay & Thương mại', 'order_index': 2},
      'topic_03_art.txt': {'name_vi': 'Nghệ thuật & Chân dung', 'order_index': 3},
      'topic_04_taste.txt': {'name_vi': 'Khoa học vị giác', 'order_index': 4},
      'topic_05_self_driving.txt': {'name_vi': 'Xe tự lái & Công nghệ', 'order_index': 5},
      'topic_06_robots.txt': {'name_vi': 'Robot & Tâm lý học', 'order_index': 6},
      'topic_07_swarm.txt': {'name_vi': 'Trí tuệ bầy đàn', 'order_index': 7},
      'topic_08_architecture.txt': {'name_vi': 'Kiến trúc & Xây dựng', 'order_index': 8},
      'topic_09_communication.txt': {'name_vi': 'Giao tiếp & Xã hội', 'order_index': 9},
      'topic_10_expedition.txt': {'name_vi': 'Thám hiểm Nam Cực', 'order_index': 10},
      'topic_11_agriculture.txt': {'name_vi': 'Nông nghiệp hiện đại', 'order_index': 11},
      'topic_12_literary.txt': {'name_vi': 'Di sản văn học', 'order_index': 12},
      'topic_13_forest.txt': {'name_vi': 'Hệ sinh thái rừng', 'order_index': 13},
      'topic_14_marine.txt': {'name_vi': 'Sinh học biển', 'order_index': 14},
      'topic_15_space.txt': {'name_vi': 'Y học vũ trụ & Giáo dục', 'order_index': 15},
      'topic_16_hotel.txt': {'name_vi': 'Khách sạn & An toàn', 'order_index': 16},
      'topic_17_wildlife.txt': {'name_vi': 'Bảo vệ động vật hoang dã', 'order_index': 17},
    };
  }

  // ─── TOPICS ──────────────────────────────────────────────────────────────

  Future<List<Topic>> getAllTopics() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT t.*,
        (SELECT COUNT(*) FROM words w WHERE w.topic_id = t.id) AS word_count,
        ps.words_done AS pending_words_done
      FROM topics t
      LEFT JOIN pending_sessions ps ON ps.topic_id = t.id
      ORDER BY t.order_index ASC
    ''');
    return maps.map((m) => Topic.fromMap(m)).toList();
  }

  Future<void> updateTopic(Topic topic) async {
    final db = await database;
    await db.update(
      'topics',
      topic.toMap(),
      where: 'id = ?',
      whereArgs: [topic.id],
    );
  }

  // ─── PENDING SESSION ─────────────────────────────────────────────────────

  Future<void> savePendingSession({
    required int topicId,
    required int? currentWordId,
    required List<int> queueIds,
    required Map<int, int> retryStack,
    required Set<int> stackedIds,
    required int stackCount,
    required int elapsedSeconds,
    required int startedAt,
    required int wordsDone,
  }) async {
    final db = await database;
    await db.insert(
      'pending_sessions',
      {
        'topic_id': topicId,
        'current_word_id': currentWordId,
        'queue_ids': jsonEncode(queueIds),
        'retry_stack': jsonEncode(retryStack),
        'stacked_ids': jsonEncode(stackedIds.toList()),
        'stack_count': stackCount,
        'elapsed_seconds': elapsedSeconds,
        'started_at': startedAt,
        'words_done': wordsDone,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> loadPendingSession(int topicId) async {
    final db = await database;
    final result = await db.query(
      'pending_sessions',
      where: 'topic_id = ?',
      whereArgs: [topicId],
      limit: 1,
    );
    if (result.isEmpty) return null;
    final row = result.first;
    return {
      'current_word_id': row['current_word_id'] as int?,
      'queue_ids': (jsonDecode(row['queue_ids'] as String) as List).cast<int>(),
      'retry_stack': (jsonDecode(row['retry_stack'] as String) as Map)
          .map((k, v) => MapEntry(int.parse(k.toString()), v as int)),
      'stacked_ids': (jsonDecode(row['stacked_ids'] as String) as List).cast<int>(),
      'stack_count': row['stack_count'] as int,
      'elapsed_seconds': row['elapsed_seconds'] as int,
      'started_at': row['started_at'] as int,
    };
  }

  Future<void> clearPendingSession(int topicId) async {
    final db = await database;
    await db.delete(
      'pending_sessions',
      where: 'topic_id = ?',
      whereArgs: [topicId],
    );
  }

  // ─── WORDS ───────────────────────────────────────────────────────────────

  Future<List<Word>> getWordsByTopic(int topicId) async {
    final db = await database;
    final maps = await db.query(
      'words',
      where: 'topic_id = ?',
      whereArgs: [topicId],
    );
    return maps.map((m) => Word.fromMap(m)).toList();
  }

  Future<void> updateWord(Word word) async {
    final db = await database;
    await db.update(
      'words',
      word.toMap(),
      where: 'id = ?',
      whereArgs: [word.id],
    );
  }

  /// Lấy tất cả từ đến hạn ôn (next_review_at <= now, level 1-4)
  Future<List<Word>> getWordsDueForReview() async {
    final db = await database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final maps = await db.query(
      'words',
      where: 'level >= 1 AND level <= 4 AND next_review_at <= ?',
      whereArgs: [nowMs],
    );
    return maps.map((m) => Word.fromMap(m)).toList();
  }

  /// Thời điểm ôn gần nhất (từ chưa đến hạn)
  Future<int?> getNextReviewTime() async {
    final db = await database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final result = await db.rawQuery(
      'SELECT MIN(next_review_at) as next_time FROM words WHERE level >= 1 AND level <= 4 AND next_review_at > ?',
      [nowMs],
    );
    return result.first['next_time'] as int?;
  }

  /// Số từ theo từng level
  Future<Map<int, int>> getWordCountByLevel() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT level, COUNT(*) as count FROM words WHERE level >= 1 GROUP BY level',
    );
    final map = <int, int>{};
    for (final row in result) {
      map[row['level'] as int] = row['count'] as int;
    }
    return map;
  }

  /// Cập nhật level cho nhiều từ sau khi ôn xong
  Future<void> levelUpWords(List<int> wordIds) async {
    final db = await database;
    final levelDelays = {
      1: 30 * 60 * 1000,          // 30 phút
      2: 6 * 60 * 60 * 1000,      // 6 tiếng
      3: 12 * 60 * 60 * 1000,     // 12 tiếng
      4: 24 * 60 * 60 * 1000,     // 24 tiếng
    };

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();

    for (final wordId in wordIds) {
      final maps = await db.query('words', where: 'id = ?', whereArgs: [wordId], limit: 1);
      if (maps.isEmpty) continue;
      final word = Word.fromMap(maps.first);
      if (word.level >= 5) continue;

      final newLevel = word.level + 1;
      final delay = levelDelays[word.level] ?? 0;
      batch.update(
        'words',
        {'level': newLevel, 'next_review_at': nowMs + delay},
        where: 'id = ?',
        whereArgs: [wordId],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Đặt level 1 cho tất cả từ trong topic sau khi học xong
  Future<void> initWordsAfterLearn(int topicId) async {
    final db = await database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final delay = 30 * 60 * 1000; // 30 phút

    await db.update(
      'words',
      {'level': 1, 'next_review_at': nowMs + delay},
      where: 'topic_id = ? AND level = 0',
      whereArgs: [topicId],
    );
  }

  // ─── SESSIONS ────────────────────────────────────────────────────────────

  Future<int> insertSession(Session session) async {
    final db = await database;
    return await db.insert('sessions', session.toMap());
  }

  Future<void> updateSession(Session session) async {
    final db = await database;
    await db.update(
      'sessions',
      session.toMap(),
      where: 'id = ?',
      whereArgs: [session.id],
    );
  }

  // ─── SETTINGS ────────────────────────────────────────────────────────────

  Future<String> getSetting(String key, {String defaultValue = ''}) async {
    final db = await database;
    final result = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (result.isEmpty) return defaultValue;
    return result.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
