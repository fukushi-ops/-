import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/screens/class/lesson_data.dart';
import 'package:my_app/screens/task/task_data.dart';
import 'package:my_app/services/home_widget_service.dart';

void main() {
  test('widget assignment data omits submitted and invalid-date tasks', () {
    final encoded = HomeWidgetService.encodeTasks([
      Task(title: '後の課題', subject: '', deadline: '2030-05-03'),
      Task(title: 'B課題', subject: '', deadline: '2030-05-01'),
      Task(title: '提出済み', subject: '', deadline: '2030-05-01', isDone: true),
      Task(title: 'A課題', subject: '', deadline: '2030-05-01'),
      Task(title: '先の課題', subject: '', deadline: '2030-05-01'),
      Task(title: '日付なし', subject: '', deadline: '締切未設定'),
    ]);

    expect(jsonDecode(encoded), [
      {'title': 'A課題', 'deadline': '2030-05-01'},
      {'title': 'B課題', 'deadline': '2030-05-01'},
      {'title': '先の課題', 'deadline': '2030-05-01'},
      {'title': '後の課題', 'deadline': '2030-05-03'},
    ]);
  });

  test('widget timetable data sorts lessons and omits belongings', () {
    final encoded = HomeWidgetService.encodeLessons({
      '月': [
        Lesson(name: '6限', room: '', periodNumber: 6),
        Lesson(name: '5限', room: '', periodNumber: 5),
        Lesson(name: '4限', room: '', periodNumber: 4),
        Lesson(name: '3限', room: '', periodNumber: 3),
        Lesson(name: '2限', room: '', periodNumber: 2, belongings: 'ノート、筆箱'),
        Lesson(name: '1限', room: '', periodNumber: 1),
      ],
    });

    expect(jsonDecode(encoded), {
      '月': [
        {'name': '1限', 'time': '1限'},
        {'name': '2限', 'time': '2限'},
        {'name': '3限', 'time': '3限'},
        {'name': '4限', 'time': '4限'},
        {'name': '5限', 'time': '5限'},
        {'name': '6限', 'time': '6限'},
      ],
    });
  });
}
