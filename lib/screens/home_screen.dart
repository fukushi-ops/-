import 'package:flutter/material.dart';

import '../services/simple_notification_service.dart';
import '../widgets/active_term_action.dart';
import 'class/lesson_data.dart';
import 'task/task_data.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  final Future<void> Function(int termId) onTermSelected;
  final ValueChanged<int> onSelectTab;
  final int refreshToken;

  const HomeScreen({
    super.key,
    required this.userName,
    required this.onTermSelected,
    required this.onSelectTab,
    required this.refreshToken,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final formattedDate = "${now.month}月${now.day}日（${_weekday(now.weekday)}）";
    final today = _weekday(now.weekday);
    final highPriorityTasks =
        TaskData.tasks
            .where((task) => !task.isDone && task.priority == 1)
            .toList()
          ..sort((a, b) {
            final aDeadline = DateTime.tryParse(a.deadline.trim());
            final bDeadline = DateTime.tryParse(b.deadline.trim());
            if (aDeadline == null) return bDeadline == null ? 0 : 1;
            if (bDeadline == null) return -1;
            return aDeadline.compareTo(bDeadline);
          });

    final weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));

    final weeklyTasks =
        TaskData.tasks.where((task) {
          final deadline = DateTime.tryParse(task.deadline.trim());
          return deadline != null &&
              !deadline.isBefore(weekStart) &&
              deadline.isBefore(weekEnd);
        }).toList()..sort((a, b) {
          final aDeadline = DateTime.tryParse(a.deadline.trim());
          final bDeadline = DateTime.tryParse(b.deadline.trim());
          if (aDeadline == null) return bDeadline == null ? 0 : 1;
          if (bDeadline == null) return -1;
          return aDeadline.compareTo(bDeadline);
        });

    final completedWeeklyTasks = weeklyTasks
        .where((task) => task.isDone)
        .toList();
    final pendingWeeklyTasks = weeklyTasks
        .where((task) => !task.isDone)
        .toList();

    final weeklyProgress = weeklyTasks.isEmpty
        ? 0.0
        : completedWeeklyTasks.length / weeklyTasks.length;

    final lessons = List<Lesson>.from(
      LessonData.lessonsByDay[today] ?? const <Lesson>[],
    )..sort((a, b) => a.periodNumber.compareTo(b.periodNumber));

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7F9),
        elevation: 0,
        centerTitle: true,
        title: ActiveTermAction(
          onTermSelected: widget.onTermSelected,
          labelStyle: const TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () async {
              await NotificationService.initialize();
              await NotificationService.showTestNotification();
            },
            icon: const Icon(Icons.notifications_none, color: Colors.black),
          ),
        ],
      ),

      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            children: [
              // =========================
              // 今日の授業
              // =========================
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE6EAF0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formattedDate,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF667085),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '今日の授業  ${lessons.length}件',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (lessons.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F8FA),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.event_available,
                              size: 34,
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            const SizedBox(height: 8),
                            const Text('今日は授業がありません'),
                          ],
                        ),
                      )
                    else
                      ...lessons.indexed.map((entry) {
                        final index = entry.$1;
                        final lesson = entry.$2;
                        final color = lesson.colorValue == null
                            ? Theme.of(context).colorScheme.primary
                            : Color(lesson.colorValue!);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: lesson.colorValue == null
                                ? Colors.white
                                : color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border(
                              left: BorderSide(color: color, width: 5),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '時限目',
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    0,
                                    14,
                                    12,
                                    14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lesson.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      const SizedBox(height: 7),
                                      _HomeLessonDetail(
                                        icon: Icons.access_time,
                                        text: '${lesson.periodNumber}限',
                                      ),
                                      const SizedBox(height: 4),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 優先度の高い課題
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE6EAF0)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.priority_high_rounded,
                              color: Color(0xFFB54735),
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '優先度の高い課題',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: const Color(0xFFB54735),
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ],
                        ),
                        Text(
                          '${highPriorityTasks.length}件',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF667085)),
                        ),
                      ],
                    ),

                    const Divider(color: Color(0xFFE6EAF0)),

                    const SizedBox(height: 10),

                    if (highPriorityTasks.isEmpty)
                      const Text('未提出の高優先度課題はありません')
                    else
                      ...highPriorityTasks.map(
                        (task) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.description,
                                size: 34,
                                color: Color(0xFFB7791F),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${task.subject}　${task.title}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${task.deadline} 締切',
                                      style: const TextStyle(
                                        color: Color(0xFFB54735),
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 今週の課題
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE6EAF0)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.checklist_rounded,
                              color: Color(0xFF3569A8),
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '今週の課題',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: const Color(0xFF3569A8),
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ],
                        ),
                        Text(
                          '${completedWeeklyTasks.length} / ${weeklyTasks.length}件',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: const Color(0xFF667085),
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LinearProgressIndicator(
                              value: weeklyProgress,
                              minHeight: 10,
                              backgroundColor: Colors.white,
                              valueColor: const AlwaysStoppedAnimation(
                                Color(0xFF6554C0),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${(weeklyProgress * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF344054),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (weeklyTasks.isEmpty)
                      Text(
                        '今週締切の課題はありません',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else ...[
                      if (completedWeeklyTasks.isNotEmpty)
                        _WeeklyTaskGroup(
                          title: '完了した課題',
                          tasks: completedWeeklyTasks,
                          color: Colors.teal,
                          icon: Icons.check_circle_outline,
                        ),
                      if (pendingWeeklyTasks.isNotEmpty)
                        _WeeklyTaskGroup(
                          title: '未完了の課題',
                          tasks: pendingWeeklyTasks,
                          color: Colors.deepOrange,
                          icon: Icons.radio_button_unchecked,
                        ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyTaskGroup extends StatelessWidget {
  const _WeeklyTaskGroup({
    required this.title,
    required this.tasks,
    required this.color,
    required this.icon,
  });

  final String title;
  final List<Task> tasks;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                '$title (${tasks.length})',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...tasks.map((task) {
            final deadline = DateTime.tryParse(task.deadline.trim());
            final deadlineLabel = deadline == null
                ? '締切未設定'
                : '${deadline.month}月${deadline.day}日締切';
            return Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${task.subject}・$deadlineLabel',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _HomeLessonDetail extends StatelessWidget {
  const _HomeLessonDetail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: Theme.of(context).colorScheme.secondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

String _weekday(int w) {
  const weekdays = ["月", "火", "水", "木", "金", "土", "日"];
  return weekdays[w - 1];
}
