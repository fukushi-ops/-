import 'package:flutter/material.dart';

import '../../data/repository/lesson_repository.dart';
import '../class/lesson_data.dart';
import 'attendance_data.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime selectedDate = DateUtils.dateOnly(DateTime.now());
  bool isLoading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadAttendance(showLoading: false);
  }

  Future<void> _loadAttendance({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      await AttendanceStorage.load();
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = error.toString();
      });
    }
  }

  Future<void> _changeStatus(Lesson lesson, AttendanceStatus? status) async {
    final save = AttendanceStorage.setStatus(selectedDate, lesson, status);
    setState(() {});

    try {
      await save;
    } catch (error) {
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('出席状況を保存できませんでした: $error')));
    }
  }

  Future<void> _selectDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: today,
    );

    if (selected != null) {
      setState(() {
        selectedDate = DateUtils.dateOnly(selected);
      });
    }
  }

  Widget _buildSubjectSummary(BuildContext context) {
    final lessonsBySubject = <String, List<Lesson>>{};
    for (final lessons in LessonData.lessonsByDay.values) {
      for (final lesson in lessons) {
        lessonsBySubject.putIfAbsent(lesson.name, () => []).add(lesson);
      }
    }

    final subjects = lessonsBySubject.keys.toList()..sort();
    if (subjects.isEmpty) {
      return const Center(child: Text('時間割に登録された科目がありません'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            '${LessonRepository.activeTermName ?? '現在の学期'}の記録',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        for (final subject in subjects)
          Builder(
            builder: (context) {
              final records =
                  lessonsBySubject[subject]!
                      .expand(AttendanceStorage.recordsForLesson)
                      .toList()
                    ..sort((a, b) => b.date.compareTo(a.date));
              final absenceCount = records
                  .where((record) => record.status == AttendanceStatus.absent)
                  .length;
              final earlyLeaveCount = records
                  .where(
                    (record) => record.status == AttendanceStatus.earlyLeave,
                  )
                  .length;
              final excusedCount = records
                  .where((record) => record.status == AttendanceStatus.excused)
                  .length;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ExpansionTile(
                  title: Text(
                    subject,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '欠席 $absenceCount回 ・ 早退 $earlyLeaveCount回 ・ 公欠 $excusedCount回',
                  ),
                  children: records.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Text('記録はありません'),
                          ),
                        ]
                      : [
                          for (final record in records)
                            ListTile(
                              dense: true,
                              title: Text(
                                '${record.date.month}月${record.date.day}日（${_weekday(record.date.weekday)}）'
                                '・${record.lesson.periodNumber}限',
                              ),
                              subtitle: Text(record.status.label),
                            ),
                        ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildDailyRegister(
    BuildContext context,
    String weekday,
    List<Lesson> lessons,
  ) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('欠席・早退・公欠があった授業だけ記録してください。'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: '前の日',
                onPressed: () {
                  setState(() {
                    selectedDate = selectedDate.subtract(
                      const Duration(days: 1),
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left),
              ),
              TextButton(
                onPressed: _selectDate,
                child: Text(
                  '${selectedDate.year}年${selectedDate.month}月${selectedDate.day}日（$weekday）',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: '次の日',
                onPressed: DateUtils.isSameDay(selectedDate, DateTime.now())
                    ? null
                    : () {
                        setState(() {
                          selectedDate = selectedDate.add(
                            const Duration(days: 1),
                          );
                        });
                      },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: lessons.isEmpty
              ? const Center(child: Text('この日の授業は登録されていません'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: lessons.length,
                  itemBuilder: (context, index) {
                    final lesson = lessons[index];
                    final status = AttendanceStorage.statusFor(
                      selectedDate,
                      lesson,
                    );

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      color: lesson.colorValue == null
                          ? null
                          : Color(lesson.colorValue!).withValues(alpha: 0.16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lesson.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text('${lesson.periodNumber}限 · ${lesson.room}'),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              children: AttendanceStatus.values
                                  .map(
                                    (option) => ChoiceChip(
                                      label: Text(option.label),
                                      selected: status == option,
                                      onSelected: (_) =>
                                          _changeStatus(lesson, option),
                                    ),
                                  )
                                  .toList(),
                            ),
                            if (status != null)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => _changeStatus(lesson, null),
                                  child: const Text('記録を取り消す'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final weekday = _weekday(selectedDate.weekday);
    final lessons = List<Lesson>.from(
      LessonData.lessonsByDay[weekday] ?? const <Lesson>[],
    )..sort((a, b) => a.periodNumber.compareTo(b.periodNumber));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('出欠記録'),
          bottom: const TabBar(
            tabs: [
              Tab(text: '科目別'),
              Tab(text: '日付ごとに記録'),
            ],
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('出欠記録を読み込めませんでした。'),
                      const SizedBox(height: 8),
                      Text(loadError!),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadAttendance,
                        child: const Text('再試行'),
                      ),
                    ],
                  ),
                ),
              )
            : TabBarView(
                children: [
                  _buildSubjectSummary(context),
                  _buildDailyRegister(context, weekday, lessons),
                ],
              ),
      ),
    );
  }
}

String _weekday(int weekday) {
  const weekdays = ['月', '火', '水', '木', '金', '土', '日'];
  return weekdays[weekday - 1];
}
