import 'package:flutter/material.dart';
import '../../models/topic.dart';

class SummaryScreen extends StatelessWidget {
  final Topic topic;
  final int durationSeconds;
  final int wordsStudied;
  final int stackCount;
  final bool isBestTime;

  const SummaryScreen({
    super.key,
    required this.topic,
    required this.durationSeconds,
    required this.wordsStudied,
    required this.stackCount,
    required this.isBestTime,
  });

  String _formatTime(int seconds) {
    final h = (seconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final bestTime = topic.bestTimeSeconds;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),

              // Icon thành công
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFF34C759).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: Color(0xFF34C759),
                  size: 44,
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                'Hoàn thành!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A1A2E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                topic.nameVi,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade500,
                ),
              ),

              const SizedBox(height: 36),

              // Stats card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _StatRow(
                      icon: Icons.timer_outlined,
                      iconColor: const Color(0xFF4F7FFA),
                      label: 'Thời gian lần này',
                      value: _formatTime(durationSeconds),
                    ),
                    Divider(height: 1, color: Colors.grey.shade100),
                    _StatRow(
                      icon: Icons.emoji_events,
                      iconColor: Colors.amber.shade600,
                      label: 'Nhanh nhất',
                      value: bestTime != null ? _formatTime(bestTime) : '-',
                      badge: isBestTime ? 'Kỷ lục mới!' : null,
                    ),
                    Divider(height: 1, color: Colors.grey.shade100),
                    _StatRow(
                      icon: Icons.menu_book_outlined,
                      iconColor: const Color(0xFF34C759),
                      label: 'Số từ đã học',
                      value: '$wordsStudied từ',
                    ),
                    Divider(height: 1, color: Colors.grey.shade100),
                    _StatRow(
                      icon: Icons.layers_outlined,
                      iconColor: Colors.orange.shade500,
                      label: 'Từ vào stack',
                      value: '$stackCount từ',
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        // Quay lại và học lại (pop 2 màn hình)
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Học lại'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.home_outlined),
                      label: const Text('Xong'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F7FFA),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String? badge;

  const _StatRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const Spacer(),
          if (badge != null) ...[
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Text(
                badge!,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.amber.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A1A2E),
            ),
          ),
        ],
      ),
    );
  }
}
