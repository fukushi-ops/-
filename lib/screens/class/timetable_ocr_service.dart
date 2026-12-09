import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'lesson_data.dart';

class TimetableOcrService {
  static const _weekdays = ['月', '火', '水', '木', '金', '土', '日'];

  static Future<List<LessonImport>> recognize(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.japanese);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return _parseLines([
        for (final block in result.blocks)
          for (final line in block.lines)
            _OcrLine(line.text.trim(), line.boundingBox),
      ]);
    } finally {
      await recognizer.close();
    }
  }

  @visibleForTesting
  static List<LessonImport> parseLinesForTesting(
    List<({String text, Rect bounds})> lines,
  ) {
    return _parseLines([
      for (final line in lines) _OcrLine(line.text.trim(), line.bounds),
    ]);
  }

  static List<LessonImport> _parseLines(List<_OcrLine> lines) {
    final headers = <String, _OcrLine>{};
    final weekdayPattern = RegExp(r'^[（(]?([月火水木金土日])(?:曜(?:日)?)?[)）]?$');

    for (final line in lines) {
      final match = weekdayPattern.firstMatch(_normalizeOcrText(line.text));
      if (match != null) {
        headers.putIfAbsent(match.group(1)!, () => line);
      }
    }

    final sortedHeaders = headers.entries.toList()
      ..sort((a, b) => a.value.centerX.compareTo(b.value.centerX));
    if (sortedHeaders.length < 2) {
      throw const FormatException('曜日の見出しを読み取れませんでした。曜日が横並びの時間割画像を選んでください。');
    }

    final headerBottom = sortedHeaders
        .map((entry) => entry.value.bounds.bottom)
        .reduce(math.max);
    final firstCenterX = sortedHeaders.first.value.centerX;
    final secondCenterX = sortedHeaders[1].value.centerX;
    final lastCenterX = sortedHeaders.last.value.centerX;
    final previousCenterX =
        sortedHeaders[sortedHeaders.length - 2].value.centerX;
    final leftBoundary = firstCenterX - (secondCenterX - firstCenterX) / 2;
    final rightBoundary = lastCenterX + (lastCenterX - previousCenterX) / 2;

    final periods = <({int number, double centerY})>[];
    final periodPattern = RegExp(r'^(?:第)?([1-9])(?:限目?|時限)?$');
    for (final line in lines) {
      final match = line.centerX < leftBoundary
          ? periodPattern.firstMatch(_normalizeOcrText(line.text))
          : null;
      if (line.bounds.top > headerBottom && match != null) {
        periods.add((
          number: int.parse(match.group(1)!),
          centerY: line.centerY,
        ));
      }
    }
    periods.sort((a, b) => a.centerY.compareTo(b.centerY));

    final cellLines = <({String weekday, _OcrLine line})>[];
    for (final line in lines) {
      final normalizedText = _normalizeOcrText(line.text);
      if (line.bounds.top <= headerBottom ||
          periodPattern.hasMatch(normalizedText) ||
          weekdayPattern.hasMatch(normalizedText)) {
        continue;
      }

      if (line.centerX < leftBoundary || line.centerX >= rightBoundary) {
        continue;
      }

      for (var index = 0; index < sortedHeaders.length; index++) {
        final centerX = sortedHeaders[index].value.centerX;
        final left = index == 0
            ? leftBoundary
            : (sortedHeaders[index - 1].value.centerX + centerX) / 2;
        final right = index == sortedHeaders.length - 1
            ? rightBoundary
            : (centerX + sortedHeaders[index + 1].value.centerX) / 2;
        if (line.centerX >= left && line.centerX < right) {
          cellLines.add((weekday: sortedHeaders[index].key, line: line));
          break;
        }
      }
    }

    if (cellLines.isEmpty) {
      throw const FormatException('時間割の授業名を読み取れませんでした。画像の文字が鮮明か確認してください。');
    }

    final rowCenters = periods.isNotEmpty
        ? periods.map((period) => period.centerY).toList()
        : _clusterRows(cellLines.map((cell) => cell.line).toList());
    final cells = <(String, int), List<String>>{};
    for (final cell in cellLines) {
      final rowIndex = _nearestRow(cell.line.centerY, rowCenters);
      if (periods.length > 1 &&
          !_isWithinPeriodRow(cell.line.centerY, rowIndex, rowCenters)) {
        continue;
      }
      cells.putIfAbsent((cell.weekday, rowIndex), () => []).add(cell.line.text);
    }

    final imports = <LessonImport>[];
    for (final entry in cells.entries) {
      final (weekday, rowIndex) = entry.key;
      final period = periods.isNotEmpty
          ? periods[rowIndex].number
          : rowIndex + 1;
      final name = entry.value.join(' / ').trim();
      if (name.isEmpty) continue;

      imports.add(
        LessonImport(
          weekday: weekday,
          lesson: Lesson(name: name, room: '', periodNumber: period),
        ),
      );
    }

    imports.sort((a, b) {
      final dayOrder =
          _weekdays.indexOf(a.weekday) - _weekdays.indexOf(b.weekday);
      return dayOrder != 0
          ? dayOrder
          : a.lesson.periodNumber.compareTo(b.lesson.periodNumber);
    });
    return imports;
  }

  static String _normalizeOcrText(String text) {
    return text
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAllMapped(
          RegExp(r'[０-９]'),
          (match) => String.fromCharCode(
            match.group(0)!.codeUnitAt(0) -
                '０'.codeUnitAt(0) +
                '0'.codeUnitAt(0),
          ),
        );
  }

  static bool _isWithinPeriodRow(
    double centerY,
    int rowIndex,
    List<double> rowCenters,
  ) {
    var halfRowHeight = double.infinity;
    if (rowIndex > 0) {
      halfRowHeight = math.min(
        halfRowHeight,
        (rowCenters[rowIndex] - rowCenters[rowIndex - 1]).abs() / 2,
      );
    }
    if (rowIndex < rowCenters.length - 1) {
      halfRowHeight = math.min(
        halfRowHeight,
        (rowCenters[rowIndex + 1] - rowCenters[rowIndex]).abs() / 2,
      );
    }
    return (centerY - rowCenters[rowIndex]).abs() < halfRowHeight;
  }

  static List<double> _clusterRows(List<_OcrLine> lines) {
    final sorted = lines.toList()
      ..sort((a, b) => a.centerY.compareTo(b.centerY));
    final heights = sorted.map((line) => line.bounds.height).toList()..sort();
    final medianHeight = heights[heights.length ~/ 2];
    final threshold = math.max(14.0, medianHeight * 1.6);
    final rows = <double>[];
    var count = 0;

    for (final line in sorted) {
      if (rows.isEmpty || line.centerY - rows.last > threshold) {
        rows.add(line.centerY);
        count = 1;
      } else {
        rows[rows.length - 1] =
            (rows.last * count + line.centerY) / (count + 1);
        count++;
      }
    }
    return rows;
  }

  static int _nearestRow(double centerY, List<double> rowCenters) {
    var nearest = 0;
    var distance = double.infinity;
    for (var index = 0; index < rowCenters.length; index++) {
      final candidate = (centerY - rowCenters[index]).abs();
      if (candidate < distance) {
        nearest = index;
        distance = candidate;
      }
    }
    return nearest;
  }
}

class _OcrLine {
  const _OcrLine(this.text, this.bounds);

  final String text;
  final Rect bounds;

  double get centerX => bounds.center.dx;
  double get centerY => bounds.center.dy;
}
