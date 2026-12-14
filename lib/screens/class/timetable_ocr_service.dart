import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'lesson_data.dart';

class TimetableOcrService {
  static const _weekdays = ['月', '火', '水', '木', '金', '土', '日'];
  static final _weekdayPattern = RegExp(r'^[（(]?([月火水木金土日])(?:曜(?:日)?)?[)）]?$');
  static final _periodPattern = RegExp(
    r'^(?:第)?(1[0-2]|[1-9])(?:限(?:目)?|時限)?$',
  );

  static Future<List<LessonImport>> recognize(String imagePath) async {
    final processedPath = await _preprocessImage(imagePath);
    try {
      final recognizer = TextRecognizer(script: TextRecognitionScript.japanese);
      try {
        final result = await recognizer.processImage(
          InputImage.fromFilePath(processedPath),
        );
        final lines = <_OcrLine>[];
        var groupId = 0;
        for (final block in result.blocks) {
          for (final line in block.lines) {
            final lineGroupId = groupId++;
            if (line.elements.length > 1) {
              lines.addAll([
                for (final element in line.elements)
                  _OcrLine(
                    element.text.trim(),
                    element.boundingBox,
                    lineGroupId,
                  ),
              ]);
            } else {
              lines.add(
                _OcrLine(line.text.trim(), line.boundingBox, lineGroupId),
              );
            }
          }
        }
        return _parseLines(_expandWeekdayLines(lines));
      } finally {
        await recognizer.close();
      }
    } finally {
      await File(processedPath).delete();
    }
  }

  static Future<String> _preprocessImage(String imagePath) async {
    final imageBytes = await File(imagePath).readAsBytes();
    final enhancedBytes = await compute(_enhanceImage, imageBytes);
    final temporaryDirectory = await getTemporaryDirectory();
    final output = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}'
      'timetable_ocr_${DateTime.now().microsecondsSinceEpoch}.png',
    );
    await output.writeAsBytes(enhancedBytes, flush: true);
    return output.path;
  }

  static Uint8List _enhanceImage(Uint8List imageBytes) {
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      throw const FormatException('画像を読み込めませんでした。別の画像を選んでください。');
    }

    final oriented = img.bakeOrientation(decoded);
    final grayscale = img.grayscale(oriented);
    final normalized = img.normalize(grayscale, min: 0, max: 255);
    final longestSide = math.max(normalized.width, normalized.height);
    final scale = longestSide < 2000 ? math.min(2.0, 2000 / longestSide) : 1.0;
    final resized = scale > 1
        ? img.copyResize(
            normalized,
            width: (normalized.width * scale).round(),
            height: (normalized.height * scale).round(),
          )
        : normalized;
    return Uint8List.fromList(img.encodePng(resized));
  }

  @visibleForTesting
  static Uint8List preprocessImageBytesForTesting(Uint8List imageBytes) {
    return _enhanceImage(imageBytes);
  }

  @visibleForTesting
  static List<LessonImport> parseLinesForTesting(
    List<({String text, Rect bounds})> lines,
  ) {
    return _parseLines(
      _expandWeekdayLines([
        for (var index = 0; index < lines.length; index++)
          _OcrLine(lines[index].text.trim(), lines[index].bounds, index),
      ]),
    );
  }

  static List<_OcrLine> _expandWeekdayLines(List<_OcrLine> lines) {
    final expanded = <_OcrLine>[];
    for (final line in lines) {
      final normalizedText = _normalizeOcrText(line.text);
      if (RegExp(r'^[月火水木金土日]{2,7}$').hasMatch(normalizedText)) {
        final characterWidth = line.bounds.width / normalizedText.length;
        for (var index = 0; index < normalizedText.length; index++) {
          final left = line.bounds.left + characterWidth * index;
          expanded.add(
            _OcrLine(
              normalizedText[index],
              Rect.fromLTRB(
                left,
                line.bounds.top,
                left + characterWidth,
                line.bounds.bottom,
              ),
              line.groupId,
            ),
          );
        }
      } else {
        expanded.add(line);
      }
    }
    return expanded;
  }

  static List<LessonImport> _parseLines(List<_OcrLine> lines) {
    final headers = <String, _OcrLine>{};

    for (final line in lines) {
      final match = _weekdayPattern.firstMatch(_normalizeOcrText(line.text));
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

    final columnGaps = [
      for (var index = 1; index < sortedHeaders.length; index++)
        sortedHeaders[index].value.centerX -
            sortedHeaders[index - 1].value.centerX,
    ];
    columnGaps.sort();
    final medianColumnGap = columnGaps[columnGaps.length ~/ 2];

    final periodCandidates = <_PeriodAnchor>[];
    for (final line in lines) {
      final match = line.centerX < leftBoundary
          ? _periodPattern.firstMatch(_normalizeOcrText(line.text))
          : null;
      if (line.bounds.top > headerBottom && match != null) {
        periodCandidates.add(
          _PeriodAnchor(
            number: int.parse(match.group(1)!),
            centerY: line.centerY,
            height: line.bounds.height,
          ),
        );
      }
    }
    periodCandidates.sort((a, b) => a.centerY.compareTo(b.centerY));
    final periods = <_PeriodAnchor>[];
    for (final candidate in periodCandidates) {
      if (periods.isNotEmpty) {
        final previous = periods.last;
        final sameRowThreshold = math.max(
          4.0,
          math.min(previous.height, candidate.height) * 0.6,
        );
        if ((candidate.centerY - previous.centerY).abs() <= sameRowThreshold) {
          continue;
        }
      }
      periods.add(candidate);
    }

    final cellLines = <({String weekday, _OcrLine line})>[];
    for (final line in lines) {
      final normalizedText = _normalizeOcrText(line.text);
      if (line.bounds.top <= headerBottom ||
          _periodPattern.hasMatch(normalizedText) ||
          _weekdayPattern.hasMatch(normalizedText)) {
        continue;
      }

      if (line.centerX < leftBoundary || line.centerX >= rightBoundary) {
        continue;
      }
      if (line.bounds.width > medianColumnGap * 1.7) {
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

    final rowCenters = _clusterRows(
      cellLines.map((cell) => cell.line).toList(),
    );
    final periodStep = _estimatePeriodStep(periods, rowCenters);
    final cellLinesByGroup = <(String, int, int), List<_OcrLine>>{};
    for (final cell in cellLines) {
      final rowIndex = _nearestRow(cell.line.centerY, rowCenters);
      cellLinesByGroup
          .putIfAbsent((cell.weekday, rowIndex, cell.line.groupId), () => [])
          .add(cell.line);
    }

    final cells = <(String, int), List<String>>{};
    for (final entry in cellLinesByGroup.entries) {
      final (weekday, rowIndex, _) = entry.key;
      final tokens = entry.value
        ..sort((a, b) => a.centerX.compareTo(b.centerX));
      cells
          .putIfAbsent((weekday, rowIndex), () => [])
          .add(tokens.map((line) => line.text).join());
    }

    final imports = <LessonImport>[];
    for (final entry in cells.entries) {
      final (weekday, rowIndex) = entry.key;
      final period = periods.isEmpty
          ? rowIndex + 1
          : _periodForCenter(rowCenters[rowIndex], periods, periodStep);
      if (period < 1 || period > 12) continue;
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

  static double _estimatePeriodStep(
    List<_PeriodAnchor> periods,
    List<double> rowCenters,
  ) {
    final sortedPeriods = periods.toList()
      ..sort((a, b) => a.centerY.compareTo(b.centerY));
    final labeledSteps = <double>[];
    for (var index = 1; index < sortedPeriods.length; index++) {
      final previous = sortedPeriods[index - 1];
      final current = sortedPeriods[index];
      final numberGap = (current.number - previous.number).abs();
      if (numberGap > 0) {
        labeledSteps.add(
          (current.centerY - previous.centerY).abs() / numberGap,
        );
      }
    }
    if (labeledSteps.isNotEmpty) {
      labeledSteps.sort();
      return labeledSteps[labeledSteps.length ~/ 2];
    }

    final rowGaps = [
      for (var index = 1; index < rowCenters.length; index++)
        (rowCenters[index] - rowCenters[index - 1]).abs(),
    ]..sort();
    return rowGaps.isEmpty ? 0 : rowGaps[rowGaps.length ~/ 2];
  }

  static int _periodForCenter(
    double centerY,
    List<_PeriodAnchor> periods,
    double periodStep,
  ) {
    var nearest = periods.first;
    var distance = (centerY - nearest.centerY).abs();
    for (final period in periods.skip(1)) {
      final candidateDistance = (centerY - period.centerY).abs();
      if (candidateDistance < distance) {
        nearest = period;
        distance = candidateDistance;
      }
    }
    if (periodStep <= 0) return nearest.number;

    final offset = ((centerY - nearest.centerY) / periodStep).round();
    return (nearest.number + offset).clamp(1, 12);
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
  const _OcrLine(this.text, this.bounds, this.groupId);

  final String text;
  final Rect bounds;
  final int groupId;

  double get centerX => bounds.center.dx;
  double get centerY => bounds.center.dy;
}

class _PeriodAnchor {
  const _PeriodAnchor({
    required this.number,
    required this.centerY,
    required this.height,
  });

  final int number;
  final double centerY;
  final double height;
}
