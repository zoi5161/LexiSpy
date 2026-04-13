import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../../providers/review_provider.dart';
import 'review_learn_screen.dart';

class ReviewTabScreen extends StatefulWidget {
  const ReviewTabScreen({super.key});

  @override
  State<ReviewTabScreen> createState() => _ReviewTabScreenState();
}

class _ReviewTabScreenState extends State<ReviewTabScreen> {
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final provider = context.read<ReviewProvider>();
      final nextTime = provider.nextReviewAt;
      if (nextTime == null) {
        setState(() => _remaining = Duration.zero);
        return;
      }
      final diff = nextTime - DateTime.now().millisecondsSinceEpoch;
      if (diff <= 0) {
        provider.load();
        setState(() => _remaining = Duration.zero);
      } else {
        setState(() => _remaining = Duration(milliseconds: diff));
      }
    });
  }

  String _formatCountdown(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  static const _levelColors = [
    Color(0xFFFF6B6B), // level 1
    Color(0xFFFF9F43), // level 2
    Color(0xFF48DBFB), // level 3
    Color(0xFF1DD1A1), // level 4
    Color(0xFF5F27CD), // level 5
  ];

  static const _levelLabels = [
    '30 phút',
    '6 tiếng',
    '12 tiếng',
    '24 tiếng',
    '2 ngày',
  ];

  @override
  Widget build(BuildContext context) {
    return Consumer<ReviewProvider>(
      builder: (context, provider, _) {
        if (provider.loading) {
          return const Center(child: CircularProgressIndicator());
        }

        final counts = provider.levelCounts;
        final maxCount =
            counts.values.fold(0, (a, b) => a > b ? a : b);

        return RefreshIndicator(
          onRefresh: provider.load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tiêu đề
                const Text(
                  'Tiến độ học',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A2E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tổng ${counts.values.fold(0, (a, b) => a + b)} từ đã học',
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                ),

                const SizedBox(height: 24),

                // Biểu đồ
                _buildChart(counts, maxCount),

                const SizedBox(height: 16),

                // Legend
                _buildLegend(counts),

                const SizedBox(height: 28),

                // Timer / Ôn ngay
                _buildTimerWidget(provider),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChart(Map<int, int> counts, int maxCount) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: BarChart(
        BarChartData(
          maxY: (maxCount == 0 ? 10 : maxCount * 1.3),
          barGroups: List.generate(5, (i) {
            final level = i + 1;
            final count = counts[level] ?? 0;
            return BarChartGroupData(
              x: level,
              barRods: [
                BarChartRodData(
                  toY: count.toDouble(),
                  color: _levelColors[i],
                  width: 36,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                ),
              ],
            );
          }),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'L${value.toInt()}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF666680),
                      ),
                    ),
                  );
                },
              ),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final count = counts[value.toInt()] ?? 0;
                  if (count == 0) return const SizedBox.shrink();
                  return Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1A2E),
                    ),
                  );
                },
              ),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: Colors.grey.shade100,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(enabled: false),
        ),
      ),
    );
  }

  Widget _buildLegend(Map<int, int> counts) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: List.generate(5, (i) {
        final level = i + 1;
        final count = counts[level] ?? 0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _levelColors[i],
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              'L$level: ${_levelLabels[i]} ($count từ)',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildTimerWidget(ReviewProvider provider) {
    final hasDue = provider.hasDueWords;
    final hasAny = provider.nextReviewAt != null || hasDue;

    if (!hasAny) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.hourglass_empty, color: Colors.grey.shade400),
            const SizedBox(width: 10),
            Text(
              'Chưa có từ nào cần ôn',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 15),
            ),
          ],
        ),
      );
    }

    if (hasDue) {
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReviewLearnScreen(words: provider.dueWords),
            ),
          ).then((_) => provider.load());
        },
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF4F7FFA), Color(0xFF6C63FF)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F7FFA).withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.play_circle_outline,
                  color: Colors.white, size: 24),
              const SizedBox(width: 10),
              Text(
                'Ôn ngay  •  ${provider.dueWords.length} từ',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Hiện countdown
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.hourglass_bottom, color: Colors.grey.shade400, size: 22),
          const SizedBox(width: 10),
          Text(
            _formatCountdown(_remaining),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'đến lượt ôn tiếp',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
