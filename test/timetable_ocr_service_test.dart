import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:my_app/screens/class/timetable_ocr_service.dart';

void main() {
  test('converts to grayscale, enhances contrast, and scales small images', () {
    final source = img.Image(width: 2, height: 1)
      ..setPixelRgb(0, 0, 50, 80, 110)
      ..setPixelRgb(1, 0, 180, 200, 220);
    final processed = img.decodeImage(
      TimetableOcrService.preprocessImageBytesForTesting(
        Uint8List.fromList(img.encodePng(source)),
      ),
    )!;
    final darkPixel = processed.getPixel(0, 0);
    final lightPixel = processed.getPixel(3, 0);

    expect(processed.width, 4);
    expect(processed.height, 2);
    expect(darkPixel.r, darkPixel.g);
    expect(darkPixel.g, darkPixel.b);
    expect(lightPixel.r, lightPixel.g);
    expect(lightPixel.g, lightPixel.b);
    expect(lightPixel.r, greaterThan(darkPixel.r));
  });

  test('period labels and time column do not become lessons', () {
    final lines = <({String text, Rect bounds})>[];
    const weekdayCenters = [111.0, 164.0, 217.0, 270.0, 323.0];
    const rowCenters = [150.0, 200.0, 250.0, 300.0, 400.0, 450.0];
    const weekdays = ['月', '火', '水', '木', '金'];

    for (var index = 0; index < weekdays.length; index++) {
      lines.add((
        text: weekdays[index],
        bounds: Rect.fromCenter(
          center: Offset(weekdayCenters[index], 78),
          width: 18,
          height: 16,
        ),
      ));
    }

    for (var index = 0; index < rowCenters.length; index++) {
      final centerY = rowCenters[index];
      lines
        ..add((
          text: '${index + 1}',
          bounds: Rect.fromCenter(
            center: Offset(24, centerY),
            width: 12,
            height: 16,
          ),
        ))
        ..add((
          text: '8:55',
          bounds: Rect.fromCenter(
            center: Offset(60, centerY),
            width: 30,
            height: 12,
          ),
        ));
    }

    lines
      ..add((
        text: '国語',
        bounds: Rect.fromCenter(
          center: const Offset(111, 150),
          width: 24,
          height: 16,
        ),
      ))
      ..add((
        text: '体育',
        bounds: Rect.fromCenter(
          center: const Offset(164, 150),
          width: 24,
          height: 16,
        ),
      ))
      ..add((
        text: '算数',
        bounds: Rect.fromCenter(
          center: const Offset(323, 400),
          width: 24,
          height: 16,
        ),
      ))
      ..add((
        text: '給食・そうじ・昼休み',
        bounds: Rect.fromCenter(
          center: const Offset(217, 350),
          width: 100,
          height: 16,
        ),
      ))
      ..add((
        text: '持ち物を確認しましょう',
        bounds: Rect.fromCenter(
          center: const Offset(217, 500),
          width: 100,
          height: 16,
        ),
      ));

    final lessons = TimetableOcrService.parseLinesForTesting(lines);

    expect(
      lessons
          .map(
            (item) =>
                (item.weekday, item.lesson.name, item.lesson.periodNumber),
          )
          .toList(),
      [('月', '国語', 1), ('火', '体育', 1), ('金', '算数', 5)],
    );
  });

  test('recognizes weekday variants and full-width period numbers', () {
    final lessons = TimetableOcrService.parseLinesForTesting([
      (
        text: '月曜',
        bounds: Rect.fromCenter(
          center: const Offset(100, 20),
          width: 24,
          height: 16,
        ),
      ),
      (
        text: '火 曜日',
        bounds: Rect.fromCenter(
          center: const Offset(200, 20),
          width: 30,
          height: 16,
        ),
      ),
      (
        text: '第１限',
        bounds: Rect.fromCenter(
          center: const Offset(20, 100),
          width: 30,
          height: 16,
        ),
      ),
      (
        text: '第２時限',
        bounds: Rect.fromCenter(
          center: const Offset(20, 200),
          width: 40,
          height: 16,
        ),
      ),
      (
        text: '国語',
        bounds: Rect.fromCenter(
          center: const Offset(100, 100),
          width: 24,
          height: 16,
        ),
      ),
      (
        text: '数学',
        bounds: Rect.fromCenter(
          center: const Offset(200, 200),
          width: 24,
          height: 16,
        ),
      ),
    ]);

    expect(
      lessons
          .map(
            (item) =>
                (item.weekday, item.lesson.name, item.lesson.periodNumber),
          )
          .toList(),
      [('月', '国語', 1), ('火', '数学', 2)],
    );
  });

  test('splits weekday headings recognized as one horizontal line', () {
    final lines = <({String text, Rect bounds})>[
      (text: '月火水木金', bounds: Rect.fromLTWH(75, 20, 250, 16)),
    ];
    const weekdays = ['月', '火', '水', '木', '金'];
    const subjectsByPeriod = [
      ['国語', '音楽', '国語', '音楽', '国語'],
      ['算数', '図工', '算数', '図工', '算数'],
      ['理科', '道徳', '理科', '道徳', '理科'],
      ['社会', '生活', '社会', '生活', '社会'],
      ['体育', '総合', '体育', '総合', '体育'],
      ['学活', null, '学活', null, null],
    ];

    for (var period = 0; period < subjectsByPeriod.length; period++) {
      final centerY = 100.0 + period * 50;
      lines.add((
        text: '${period + 1}',
        bounds: Rect.fromCenter(
          center: Offset(20, centerY),
          width: 12,
          height: 16,
        ),
      ));
      for (var day = 0; day < weekdays.length; day++) {
        final subject = subjectsByPeriod[period][day];
        if (subject != null) {
          lines.add((
            text: subject,
            bounds: Rect.fromCenter(
              center: Offset(100 + day * 50, centerY),
              width: 24,
              height: 16,
            ),
          ));
        }
      }
    }

    final lessons = TimetableOcrService.parseLinesForTesting(lines);

    expect(
      lessons
          .map(
            (item) =>
                (item.weekday, item.lesson.name, item.lesson.periodNumber),
          )
          .toList(),
      [
        ('月', '国語', 1),
        ('月', '算数', 2),
        ('月', '理科', 3),
        ('月', '社会', 4),
        ('月', '体育', 5),
        ('月', '学活', 6),
        ('火', '音楽', 1),
        ('火', '図工', 2),
        ('火', '道徳', 3),
        ('火', '生活', 4),
        ('火', '総合', 5),
        ('水', '国語', 1),
        ('水', '算数', 2),
        ('水', '理科', 3),
        ('水', '社会', 4),
        ('水', '体育', 5),
        ('水', '学活', 6),
        ('木', '音楽', 1),
        ('木', '図工', 2),
        ('木', '道徳', 3),
        ('木', '生活', 4),
        ('木', '総合', 5),
        ('金', '国語', 1),
        ('金', '算数', 2),
        ('金', '理科', 3),
        ('金', '社会', 4),
        ('金', '体育', 5),
      ],
    );
  });

  test(
    'interpolates missing period labels and recognizes periods above nine',
    () {
      final lessons = TimetableOcrService.parseLinesForTesting([
        (
          text: '月',
          bounds: Rect.fromCenter(
            center: const Offset(100, 20),
            width: 18,
            height: 16,
          ),
        ),
        (
          text: '火',
          bounds: Rect.fromCenter(
            center: const Offset(200, 20),
            width: 18,
            height: 16,
          ),
        ),
        (
          text: '第10限',
          bounds: Rect.fromCenter(
            center: const Offset(20, 100),
            width: 40,
            height: 16,
          ),
        ),
        (
          text: '第12限',
          bounds: Rect.fromCenter(
            center: const Offset(20, 200),
            width: 40,
            height: 16,
          ),
        ),
        (
          text: '生物',
          bounds: Rect.fromCenter(
            center: const Offset(100, 100),
            width: 24,
            height: 16,
          ),
        ),
        (
          text: '化学',
          bounds: Rect.fromCenter(
            center: const Offset(200, 150),
            width: 24,
            height: 16,
          ),
        ),
        (
          text: '物理',
          bounds: Rect.fromCenter(
            center: const Offset(100, 200),
            width: 24,
            height: 16,
          ),
        ),
      ]);

      expect(
        lessons
            .map(
              (item) =>
                  (item.weekday, item.lesson.name, item.lesson.periodNumber),
            )
            .toList(),
        [('月', '生物', 10), ('月', '物理', 12), ('火', '化学', 11)],
      );
    },
  );

  test(
    'ignores a note spanning multiple weekday columns when inferring rows',
    () {
      final lessons = TimetableOcrService.parseLinesForTesting([
        (
          text: '月',
          bounds: Rect.fromCenter(
            center: const Offset(100, 20),
            width: 18,
            height: 16,
          ),
        ),
        (
          text: '火',
          bounds: Rect.fromCenter(
            center: const Offset(200, 20),
            width: 18,
            height: 16,
          ),
        ),
        (
          text: '国語',
          bounds: Rect.fromCenter(
            center: const Offset(100, 100),
            width: 24,
            height: 16,
          ),
        ),
        (
          text: '給食・そうじ・昼休み',
          bounds: Rect.fromCenter(
            center: const Offset(150, 150),
            width: 180,
            height: 16,
          ),
        ),
        (
          text: '算数',
          bounds: Rect.fromCenter(
            center: const Offset(200, 200),
            width: 24,
            height: 16,
          ),
        ),
      ]);

      expect(
        lessons
            .map((item) => (item.lesson.name, item.lesson.periodNumber))
            .toList(),
        [('国語', 1), ('算数', 2)],
      );
    },
  );
}
