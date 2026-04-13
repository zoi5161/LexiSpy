import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../models/word.dart';
import '../../providers/settings_provider.dart';

class ReviewLearnScreen extends StatefulWidget {
  final List<Word> words;

  const ReviewLearnScreen({super.key, required this.words});

  @override
  State<ReviewLearnScreen> createState() => _ReviewLearnScreenState();
}

class _ReviewLearnScreenState extends State<ReviewLearnScreen> {
  late FlutterTts _tts;

  List<Word> _queue = [];
  final Map<Word, int> _retryStack = {};
  final Set<int> _passedWordIds = {}; // từ trả lời đúng → level up
  final Set<Word> _stackedWords = {}; // track từ đã đếm stack rồi

  Word? _currentWord;
  bool _answerShown = false;

  int _totalWords = 0;
  int _stackCount = 0;

  final Stopwatch _totalTimer = Stopwatch();
  Timer? _uiTimer;
  final Stopwatch _wordTimer = Stopwatch();

  @override
  void initState() {
    super.initState();
    _tts = FlutterTts();
    _tts.setLanguage('en-US');
    _tts.setSpeechRate(0.45);

    _queue = List.from(widget.words)..shuffle();
    _totalWords = _queue.length;

    _totalTimer.start();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _nextWord();
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    _tts.stop();
    super.dispose();
  }

  void _nextWord() {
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
      _finishReview();
      return;
    }

    setState(() {
      _currentWord = _queue.removeAt(0);
      _answerShown = false;
    });
    _wordTimer.reset();
    _wordTimer.start();
  }

  void _onKnow() {
    if (!_answerShown) {
      _wordTimer.stop();
      setState(() => _answerShown = true);
      if (_wordTimer.elapsed.inSeconds > 10) {
        _retryStack[_currentWord!] = 5;
        if (!_stackedWords.contains(_currentWord!)) {
          _stackedWords.add(_currentWord!);
          _stackCount++;
        }
      } else {
        _passedWordIds.add(_currentWord!.id!);
      }
      return;
    }
    _nextWord();
  }

  void _onDontKnow() {
    if (!_answerShown) {
      _wordTimer.stop();
      setState(() => _answerShown = true);
      _retryStack[_currentWord!] = 5;
      if (!_stackedWords.contains(_currentWord!)) {
        _stackedWords.add(_currentWord!);
        _stackCount++;
      }
      return;
    }
    _nextWord();
  }

  Future<void> _speak() async {
    if (_currentWord == null) return;
    await _tts.speak(_currentWord!.english);
  }

  Future<void> _finishReview() async {
    _totalTimer.stop();
    _uiTimer?.cancel();

    // Level up các từ trả lời đúng
    await DatabaseHelper.instance.levelUpWords(_passedWordIds.toList());

    if (!mounted) return;

    // Hiện dialog tổng kết
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Ôn xong!', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SummaryRow(
              icon: Icons.check_circle_outline,
              color: const Color(0xFF34C759),
              label: 'Đã thuộc (lên level)',
              value: '${_passedWordIds.length} từ',
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              icon: Icons.layers_outlined,
              color: Colors.orange,
              label: 'Chưa thuộc (giữ level)',
              value: '${_totalWords - _passedWordIds.length} từ',
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F7FFA),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Xong'),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  String _formatElapsed() {
    final e = _totalTimer.elapsed;
    final h = e.inHours.toString().padLeft(2, '0');
    final m = (e.inMinutes % 60).toString().padLeft(2, '0');
    final s = (e.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isEnToVi = context.watch<SettingsProvider>().isEnToVi;
    final shown = _totalWords - _queue.length;

    if (_currentWord == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ôn từ vựng')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final word = _currentWord!;
    final question = isEnToVi ? word.english : word.vietnamese;
    final answer = isEnToVi ? word.vietnamese : word.english;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Ôn từ vựng',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1A1A2E),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timer_outlined,
                    size: 16, color: Color(0xFF6C63FF)),
                const SizedBox(width: 4),
                Text(
                  _formatElapsed(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6C63FF),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Từ $shown / $_totalWords',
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
                            fontSize: 13, color: Colors.orange),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _totalWords > 0 ? (shown / _totalWords).clamp(0.0, 1.0) : 0,
                minHeight: 6,
                backgroundColor: Colors.grey.shade200,
                valueColor: const AlwaysStoppedAnimation(Color(0xFF6C63FF)),
              ),
            ),

            const SizedBox(height: 20),

            // Word card
            Expanded(
              child: Container(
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
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: _speak,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF6C63FF).withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.volume_up_outlined,
                            color: Color(0xFF6C63FF),
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_answerShown) ...[
                        Divider(color: Colors.grey.shade200),
                        const SizedBox(height: 20),
                        Text(
                          isEnToVi ? 'NGHĨA TIẾNG VIỆT' : 'TIẾNG ANH',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color:
                                const Color(0xFF34C759).withValues(alpha: 0.8),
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
                      ] else
                        Text(
                          'Nhấn "Thuộc" hoặc "Chưa thuộc"',
                          style: TextStyle(
                              fontSize: 14, color: Colors.grey.shade400),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _onDontKnow,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.close,
                              color: Colors.orange.shade700, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Chưa thuộc',
                            style: TextStyle(
                              color: Colors.orange.shade700,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: _onKnow,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: _answerShown
                            ? const Color(0xFF34C759).withValues(alpha: 0.1)
                            : const Color(0xFF6C63FF).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _answerShown
                              ? const Color(0xFF34C759).withValues(alpha: 0.3)
                              : const Color(0xFF6C63FF).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _answerShown
                                ? Icons.arrow_forward
                                : Icons.check,
                            color: _answerShown
                                ? const Color(0xFF34C759)
                                : const Color(0xFF6C63FF),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _answerShown ? 'Tiếp tục' : 'Thuộc',
                            style: TextStyle(
                              color: _answerShown
                                  ? const Color(0xFF34C759)
                                  : const Color(0xFF6C63FF),
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _SummaryRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
