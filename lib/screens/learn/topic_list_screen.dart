import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/topic_provider.dart';
import '../../models/topic.dart';
import 'learning_screen.dart';

class TopicListScreen extends StatelessWidget {
  const TopicListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TopicProvider>(
      builder: (context, provider, _) {
        if (provider.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (provider.topics.isEmpty) {
          return const Center(child: Text('Không có chủ đề nào'));
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: provider.topics.length,
          itemBuilder: (ctx, i) {
            return _TopicCard(topic: provider.topics[i]);
          },
        );
      },
    );
  }
}

class _TopicCard extends StatelessWidget {
  final Topic topic;

  const _TopicCard({required this.topic});

  String _formatTime(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    if (h > 0) return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final completed = topic.isCompleted;
    final inProgress = !completed && topic.pendingWordsDone != null;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return GestureDetector(
      onTap: () async {
        final provider = context.read<TopicProvider>();
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LearningScreen(topic: topic),
          ),
        );
        provider.loadTopics();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: completed
                ? const Color(0xFF34C759)
                : inProgress
                    ? const Color(0xFFFF9F43)
                    : Colors.grey.shade200,
            width: completed || inProgress ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Icon chủ đề
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: completed
                      ? const Color(0xFF34C759).withValues(alpha: 0.1)
                      : inProgress
                          ? const Color(0xFFFF9F43).withValues(alpha: 0.1)
                          : primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  completed
                      ? Icons.check_circle
                      : inProgress
                          ? Icons.play_circle_outline
                          : Icons.book_outlined,
                  color: completed
                      ? const Color(0xFF34C759)
                      : inProgress
                          ? const Color(0xFFFF9F43)
                          : primaryColor,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              // Nội dung
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            topic.nameVi,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1A1A2E),
                            ),
                          ),
                        ),
                        if (completed)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF34C759).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Hoàn thành',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF34C759),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else if (inProgress)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF9F43).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Đang học',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFFFF9F43),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inProgress
                          ? '${topic.pendingWordsDone}/${topic.wordCount} từ'
                          : '${topic.wordCount} từ vựng',
                      style: TextStyle(
                        fontSize: 13,
                        color: inProgress
                            ? const Color(0xFFFF9F43)
                            : Colors.grey.shade500,
                        fontWeight: inProgress
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                    if (inProgress) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: topic.wordCount > 0
                              ? (topic.pendingWordsDone! / topic.wordCount)
                                  .clamp(0.0, 1.0)
                              : 0,
                          minHeight: 5,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation(
                              Color(0xFFFF9F43)),
                        ),
                      ),
                    ],
                    if (completed) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (topic.bestTimeSeconds != null) ...[
                            Icon(Icons.emoji_events_outlined,
                                size: 14, color: Colors.amber.shade600),
                            const SizedBox(width: 4),
                            Text(
                              _formatTime(topic.bestTimeSeconds!),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.amber.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 16),
                          ],
                          if (topic.totalStackCount > 0) ...[
                            Icon(Icons.layers_outlined,
                                size: 14, color: Colors.orange.shade400),
                            const SizedBox(width: 4),
                            Text(
                              '${topic.totalStackCount} từ stack',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.orange.shade600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
