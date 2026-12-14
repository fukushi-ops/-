import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lesson_data.dart';

class TimetableImportReviewScreen extends StatefulWidget {
  const TimetableImportReviewScreen({super.key, required this.lessons});

  final List<LessonImport> lessons;

  @override
  State<TimetableImportReviewScreen> createState() =>
      _TimetableImportReviewScreenState();
}

class _TimetableImportReviewScreenState
    extends State<TimetableImportReviewScreen> {
  static const _weekdays = ['月', '火', '水', '木', '金', '土', '日'];
  late final List<_EditableLesson> _lessons;

  @override
  void initState() {
    super.initState();
    _lessons = widget.lessons.map(_EditableLesson.fromImport).toList();
  }

  @override
  void dispose() {
    for (final lesson in _lessons) {
      lesson.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_lessons.any((lesson) => lesson.name.text.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('科目が空の行があります。内容を確認してください。')));
      return;
    }
    if (_lessons.any((lesson) {
      final period = int.tryParse(lesson.periodNumber.text.trim());
      return period == null || period < 1 || period > 12;
    })) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('時限は1〜12の数字で入力してください。')));
      return;
    }

    Navigator.pop(
      context,
      _lessons
          .map(
            (item) => LessonImport(
              weekday: item.weekday,
              lesson: Lesson(
                name: item.name.text.trim(),
                room: item.room.text.trim(),
                periodNumber: int.parse(item.periodNumber.text.trim()),
              ),
            ),
          )
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('読み取り結果の確認')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              '画像から読み取った授業です。曜日・科目・時限を確認してください。教室は必要に応じて「詳細」から入力できます。',
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              itemCount: _lessons.length,
              itemBuilder: (context, index) {
                final item = _lessons[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: item.weekday,
                          decoration: const InputDecoration(labelText: '曜日'),
                          items: _weekdays
                              .map(
                                (day) => DropdownMenuItem(
                                  value: day,
                                  child: Text('$day曜日'),
                                ),
                              )
                              .toList(),
                          onChanged: (day) {
                            if (day != null) item.weekday = day;
                          },
                        ),
                        TextField(
                          controller: item.name,
                          decoration: const InputDecoration(
                            labelText: '科目（必須）',
                          ),
                        ),
                        TextField(
                          key: ValueKey('period-number-$index'),
                          controller: item.periodNumber,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: '時限（1〜12）',
                          ),
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          initiallyExpanded: item.room.text.trim().isNotEmpty,
                          title: const Text('詳細'),
                          children: [
                            TextField(
                              controller: item.room,
                              decoration: const InputDecoration(
                                labelText: '教室',
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.save_outlined),
        label: const Text('この内容で追加'),
      ),
    );
  }
}

class _EditableLesson {
  _EditableLesson({
    required this.weekday,
    required this.name,
    required this.room,
    required this.periodNumber,
  });

  factory _EditableLesson.fromImport(LessonImport item) {
    return _EditableLesson(
      weekday: item.weekday,
      name: TextEditingController(text: item.lesson.name),
      room: TextEditingController(text: item.lesson.room),
      periodNumber: TextEditingController(
        text: item.lesson.periodNumber.toString(),
      ),
    );
  }

  String weekday;
  final TextEditingController name;
  final TextEditingController room;
  final TextEditingController periodNumber;

  void dispose() {
    name.dispose();
    room.dispose();
    periodNumber.dispose();
  }
}
