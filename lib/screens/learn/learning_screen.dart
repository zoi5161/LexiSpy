import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../models/topic.dart';
import '../../models/word.dart';
import '../../models/session.dart';
import '../../providers/settings_provider.dart';
import 'summary_screen.dart';

class LearningScreen extends StatefulWidget {
  final Topic topic;

  const LearningScreen({super.key, required this.topic});

  @override
  State<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends State<LearningScreen>
    with WidgetsBindingObserver {
  late FlutterTts _tts;

  // Danh sách từ
  List<Word> _queue = [];
  // retry: word -> số từ còn phải đợi
  final Map<Word, int> _retryStack = {};

  Word? _currentWord;
  bool _answerShown = false;
  bool _loading = true;

  // Bộ đếm (chỉ từ mới)
  int _totalNewWords = 0;

  // Stack count
  int _stackCount = 0;
  final Set<Word> _stackedWords = {}; // track từ đã được đếm stack rồi

  // Đồng hồ tổng (HH:MM:SS) — dùng offset + stopwatch để restore được
  Duration _elapsedOffset = Duration.zero;
  final Stopwatch _totalTimer = Stopwatch();
  Timer? _uiTimer;
  Duration get _totalElapsed => _elapsedOffset + _totalTimer.elapsed;

  // Đồng hồ từng từ (10s rule)
  final Stopwatch _wordTimer = Stopwatch();

  late int _sessionStartedAt;
  bool _sessionFinished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tts = FlutterTts();
    _tts.setLanguage('en-US');
    _tts.setSpeechRate(0.45);
    _loadWords();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uiTimer?.cancel();
    _tts.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // App vào nền: lưu offset hiện tại và dừng stopwatch
      _elapsedOffset = _totalElapsed;
      _totalTimer.stop();
      _totalTimer.reset();
    } else if (state == AppLifecycleState.resumed) {
      // App trở lại: tiếp tục đồng hồ
      if (!_sessionFinished) _totalTimer.start();
    }
  }

  Future<void> _handleBackPressed() async {
    if (!_sessionFinished && _currentWord != null) {
      await _saveState();
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _saveState() async {
    final db = DatabaseHelper.instance;
    await db.savePendingSession(
      topicId: widget.topic.id!,
      currentWordId: _currentWord?.id,
      queueIds: _queue.map((w) => w.id!).toList(),
      retryStack: _retryStack.map((w, d) => MapEntry(w.id!, d)),
      stackedIds: _stackedWords.map((w) => w.id!).toSet(),
      stackCount: _stackCount,
      elapsedSeconds: _totalElapsed.inSeconds,
      startedAt: _sessionStartedAt,
      wordsDone: _totalNewWords - _queue.length,
    );
  }

  Future<void> _loadWords() async {
    final db = DatabaseHelper.instance;
    final allWords = await db.getWordsByTopic(widget.topic.id!);
    final wordMap = {for (final w in allWords) w.id!: w};

    final pending = await db.loadPendingSession(widget.topic.id!);

    if (pending != null) {
      // Restore session cũ
      final queueIds = pending['queue_ids'] as List<int>;
      final retryStackRaw = pending['retry_stack'] as Map<int, int>;
      final stackedIds = pending['stacked_ids'] as List<int>;
      final currentWordId = pending['current_word_id'] as int?;

      _queue = queueIds.map((id) => wordMap[id]).whereType<Word>().toList();
      for (final entry in retryStackRaw.entries) {
        final w = wordMap[entry.key];
        if (w != null) _retryStack[w] = entry.value;
      }
      for (final id in stackedIds) {
        final w = wordMap[id];
        if (w != null) _stackedWords.add(w);
      }
      _stackCount = pending['stack_count'] as int;
      _elapsedOffset = Duration(seconds: pending['elapsed_seconds'] as int);
      _sessionStartedAt = pending['started_at'] as int;
      _totalNewWords = allWords.length;

      setState(() {
        _currentWord = currentWordId != null ? wordMap[currentWordId] : null;
        _answerShown = false;
        _loading = false;
      });

      _totalTimer.start();
      _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });

      if (_currentWord == null) _nextWord();
      _wordTimer.reset();
      _wordTimer.start();
    } else {
      // Session mới
      allWords.shuffle();
      _sessionStartedAt = DateTime.now().millisecondsSinceEpoch;
      setState(() {
        _queue = allWords;
        _totalNewWords = allWords.length;
        _loading = false;
      });
      _totalTimer.start();
      _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
      _nextWord();
    }
  }

  void _nextWord() {
    // Giảm delay của từ trong retry stack
    final ready = <Word>[];
    for (final entry in _retryStack.entries.toList()) {
      _retryStack[entry.key] = entry.value - 1;
      if (_retryStack[entry.key]! <= 0) {
        ready.add(entry.key);
      }
    }
    for (final w in ready) {
      _retryStack.remove(w);
      _queue.insert(0, w);
    }

    if (_queue.isEmpty) {
      _finishSession();
      return;
    }

    final next = _queue.removeAt(0);
    setState(() {
      _currentWord = next;
      _answerShown = false;
    });

    _wordTimer.reset();
    _wordTimer.start();
  }

  void _showAnswer() {
    _wordTimer.stop();
    setState(() => _answerShown = true);

    // Nếu quá 10s → tự vào stack (dù user chọn gì)
  }

  void _onKnow() {
    if (!_answerShown) {
      _showAnswer();
      return;
    }
    // Nếu mất quá 10s → vào retry stack dù nhấn thuộc
    if (_wordTimer.elapsed.inSeconds > 10) {
      _retryStack[_currentWord!] = 5;
      if (!_stackedWords.contains(_currentWord!)) {
        _stackedWords.add(_currentWord!);
        _stackCount++;
      }
    }
    _nextWord();
  }

  void _onDontKnow() {
    if (!_answerShown) {
      _showAnswer();
      _retryStack[_currentWord!] = 5;
      if (!_stackedWords.contains(_currentWord!)) {
        _stackedWords.add(_currentWord!);
        _stackCount++;
      }
      return;
    }
    // Nhấn lần 2 sau khi thấy đáp án → tiếp tục
    _nextWord();
  }

  Future<void> _speak() async {
    if (_currentWord == null) return;
    await _tts.speak(_currentWord!.english);
  }

  Future<void> _finishSession() async {
    _sessionFinished = true;
    _totalTimer.stop();
    _uiTimer?.cancel();

    final duration = _totalElapsed.inSeconds;
    await DatabaseHelper.instance.clearPendingSession(widget.topic.id!);
    final db = DatabaseHelper.instance;

    // Lưu session
    final session = Session(
      topicId: widget.topic.id!,
      startedAt: _sessionStartedAt,
      finishedAt: DateTime.now().millisecondsSinceEpoch,
      durationSeconds: duration,
      wordsStudied: _totalNewWords,
      stackCount: _stackCount,
    );
    await db.insertSession(session);

    // Tính best time & cập nhật topic
    final isBestTime = widget.topic.bestTimeSeconds == null ||
        duration < widget.topic.bestTimeSeconds!;

    final updatedTopic = widget.topic.copyWith(
      isCompleted: true,
      bestTimeSeconds: isBestTime ? duration : widget.topic.bestTimeSeconds,
      totalStackCount: widget.topic.totalStackCount + _stackCount,
    );
    await db.updateTopic(updatedTopic);
    await db.initWordsAfterLearn(widget.topic.id!);

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SummaryScreen(
          topic: updatedTopic,
          durationSeconds: duration,
          wordsStudied: _totalNewWords,
          stackCount: _stackCount,
          isBestTime: isBestTime,
        ),
      ),
    );
  }

  String _formatElapsed() {
    final elapsed = _totalElapsed;
    final h = elapsed.inHours.toString().padLeft(2, '0');
    final m = (elapsed.inMinutes % 60).toString().padLeft(2, '0');
    final s = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final isEnToVi = settings.isEnToVi;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.topic.nameVi)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_currentWord == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.topic.nameVi)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final word = _currentWord!;
    final totalShown = _totalNewWords - _queue.length + (_answerShown ? 0 : 0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackPressed();
      },
      child: Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.topic.nameVi,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1A1A2E),
          ),
        ),
        actions: [
          // Đồng hồ tổng
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF4F7FFA).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timer_outlined,
                    size: 16, color: Color(0xFF4F7FFA)),
                const SizedBox(width: 4),
                Text(
                  _formatElapsed(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4F7FFA),
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          children: [
            // Progress
            _buildProgress(totalShown),
            const SizedBox(height: 20),

            // Card từ
            Expanded(
              child: _WordCard(
                word: word,
                isEnToVi: isEnToVi,
                answerShown: _answerShown,
                onSpeak: _speak,
              ),
            ),

            const SizedBox(height: 20),

            // Buttons
            _buildButtons(),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildProgress(int shown) {
    final progress = _totalNewWords > 0
        ? (shown / _totalNewWords).clamp(0.0, 1.0)
        : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Từ $shown / $_totalNewWords',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF666680),
              ),
            ),
            if (_stackCount > 0)
              Row(
                children: [
                  const Icon(Icons.layers, size: 14, color: Colors.orange),
                  const SizedBox(width: 4),
                  Text(
                    '$_stackCount stack',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: Colors.grey.shade200,
            valueColor:
                const AlwaysStoppedAnimation<Color>(Color(0xFF4F7FFA)),
          ),
        ),
      ],
    );
  }

  Widget _buildButtons() {
    if (!_answerShown) {
      return Row(
        children: [
          Expanded(
            child: _ActionButton(
              label: 'Chưa thuộc',
              color: Colors.orange.shade50,
              textColor: Colors.orange.shade700,
              borderColor: Colors.orange.shade200,
              icon: Icons.close,
              onTap: _onDontKnow,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              label: 'Thuộc',
              color: const Color(0xFF4F7FFA).withValues(alpha: 0.08),
              textColor: const Color(0xFF4F7FFA),
              borderColor: const Color(0xFF4F7FFA).withValues(alpha: 0.3),
              icon: Icons.check,
              onTap: _onKnow,
            ),
          ),
        ],
      );
    }

    // Sau khi hiện đáp án
    return Row(
      children: [
        Expanded(
          child: _ActionButton(
            label: 'Chưa thuộc',
            color: Colors.orange.shade50,
            textColor: Colors.orange.shade700,
            borderColor: Colors.orange.shade200,
            icon: Icons.close,
            onTap: _onDontKnow,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionButton(
            label: 'Tiếp tục',
            color: const Color(0xFF34C759).withValues(alpha: 0.1),
            textColor: const Color(0xFF34C759),
            borderColor: const Color(0xFF34C759).withValues(alpha: 0.3),
            icon: Icons.arrow_forward,
            onTap: _onKnow,
          ),
        ),
      ],
    );
  }
}

class _WordCard extends StatelessWidget {
  final Word word;
  final bool isEnToVi;
  final bool answerShown;
  final VoidCallback onSpeak;

  const _WordCard({
    required this.word,
    required this.isEnToVi,
    required this.answerShown,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    final question = isEnToVi ? word.english : word.vietnamese;
    final answer = isEnToVi ? word.vietnamese : word.english;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Label
            Text(
              isEnToVi ? 'TIẾNG ANH' : 'TIẾNG VIỆT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade400,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 16),

            // Từ câu hỏi
            Text(
              question,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1A2E),
                height: 1.3,
              ),
            ),

            // Nút loa
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onSpeak,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F7FFA).withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.volume_up_outlined,
                  color: Color(0xFF4F7FFA),
                  size: 22,
                ),
              ),
            ),

            // Divider
            const SizedBox(height: 24),
            if (answerShown) ...[
              Divider(color: Colors.grey.shade200),
              const SizedBox(height: 20),
              Text(
                isEnToVi ? 'NGHĨA TIẾNG VIỆT' : 'TIẾNG ANH',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF34C759).withValues(alpha: 0.8),
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                answer,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF34C759),
                  height: 1.3,
                ),
              ),
            ] else ...[
              Text(
                'Nhấn "Thuộc" hoặc "Chưa thuộc"',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade400,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  final Color borderColor;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.color,
    required this.textColor,
    required this.borderColor,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: textColor, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
