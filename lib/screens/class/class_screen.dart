import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/repository/lesson_repository.dart';
import '../../data/repository/subject_repository.dart';
import '../../services/home_widget_service.dart';
import '../../widgets/active_term_action.dart';
import '../../widgets/subject_dropdown_field.dart';
import 'lesson_data.dart';
import 'timetable_import_review_screen.dart';
import 'timetable_ocr_service.dart';

class ClassScreen extends StatefulWidget {
  const ClassScreen({super.key, this.refreshToken = 0, this.onTermSelected});

  final int refreshToken;
  final Future<void> Function(int termId)? onTermSelected;

  @override
  State<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends State<ClassScreen> {
  static const _allDays = ["月", "火", "水", "木", "金", "土", "日"];
  List<String> _days = const ["月", "火", "水", "木", "金", "土", "日"];
  Map<int, String> _periodTimes = {};

  @override
  void initState() {
    super.initState();
    _loadActiveWeekdays();
    _loadPeriodTimes();
  }

  Future<void> _loadPeriodTimes() async {
    try {
      final periodTimes = await LessonRepository.loadPeriodTimes();
      if (!mounted) return;
      setState(() => _periodTimes = periodTimes);
    } catch (_) {
      // 初期設定の読み込み前は授業時間を表示しない。
    }
  }

  @override
  void didUpdateWidget(covariant ClassScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadActiveWeekdays();
      _loadPeriodTimes();
    }
  }

  Future<void> _loadActiveWeekdays() async {
    try {
      final weekdays = await LessonRepository.loadActiveWeekdays();
      if (!mounted) return;
      setState(() {
        _days = _allDays.where(weekdays.contains).toList();
      });
    } catch (_) {
      // 初期設定の読み込み前は既定の平日表示を使用する。
    }
  }

  int get _weeklyPeriodCount {
    final savedCount = LessonData.lessonsByDay.values.fold<int>(
      0,
      (maxPeriod, lessons) => lessons.fold<int>(
        maxPeriod,
        (maxPeriod, lesson) =>
            lesson.periodNumber > maxPeriod ? lesson.periodNumber : maxPeriod,
      ),
    );
    final defaultCount = LessonRepository.dailyMaxPeriods;
    return savedCount > defaultCount ? savedCount : defaultCount;
  }

  Future<void> _importTimetable() async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (image == null || !mounted) return;

    try {
      final theme = Theme.of(context);
      final croppedImage = await ImageCropper().cropImage(
        sourcePath: image.path,
        maxWidth: 4096,
        maxHeight: 4096,
        compressFormat: ImageCompressFormat.png,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: '表を水平にし、曜日・時限を含める',
            toolbarColor: theme.colorScheme.surface,
            toolbarWidgetColor: theme.colorScheme.onSurface,
            backgroundColor: theme.colorScheme.surface,
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
            showCropGrid: true,
          ),
          IOSUiSettings(title: '表を水平にし、曜日・時限を含める'),
        ],
      );
      if (croppedImage == null || !mounted) return;

      final recognized = await TimetableOcrService.recognize(croppedImage.path);
      if (!mounted) return;
      final lessons = await Navigator.push<List<LessonImport>>(
        context,
        MaterialPageRoute(
          builder: (_) => TimetableImportReviewScreen(lessons: recognized),
        ),
      );
      if (lessons == null || lessons.isEmpty || !mounted) return;

      await SubjectRepository.ensureRegistered(
        termId: LessonRepository.activeTermId,
        names: lessons.map((item) => item.lesson.name),
      );
      final saved = await LessonRepository.addLessons(
        termId: LessonRepository.activeTermId,
        lessons: lessons,
      );
      if (!mounted) return;
      setState(() {
        for (final item in saved) {
          LessonData.lessonsByDay[item.weekday]!.add(item.lesson);
        }
      });
      HomeWidgetService.refreshInBackground();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${saved.length}件の授業を時間割に追加しました')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('時間割の画像取り込みに失敗しました: $error')));
    }
  }

  void _replaceLessons(String weekday, List<Lesson> replacements) {
    final lessons = LessonData.lessonsByDay[weekday]!;
    for (final replacement in replacements) {
      final lessonIndex = lessons.indexWhere(
        (lesson) =>
            replacement.lessonId != null &&
            lesson.lessonId == replacement.lessonId,
      );
      if (lessonIndex != -1) {
        lessons[lessonIndex] = replacement;
      }
    }
  }

  Future<void> _reorderWeeklyPeriods({
    required int oldIndex,
    required int newIndex,
  }) async {
    if (oldIndex == newIndex) return;

    final originalByDay = <String, List<Lesson>>{};
    final updatedByDay = <String, List<Lesson>>{};
    final periodCount = _weeklyPeriodCount;
    for (final weekday in _days) {
      final originalLessons = List<Lesson>.of(
        LessonData.lessonsByDay[weekday]!,
      );
      final lessonsByPeriod = {
        for (final lesson in originalLessons) lesson.periodNumber: lesson,
      };
      final periods = List<Lesson?>.generate(
        periodCount,
        (index) => lessonsByPeriod[index + 1],
      );
      final movedPeriod = periods.removeAt(oldIndex);
      periods.insert(newIndex, movedPeriod);
      originalByDay[weekday] = originalLessons;
      updatedByDay[weekday] = [
        for (var index = 0; index < periods.length; index++)
          if (periods[index] case final lesson?)
            Lesson(
              name: lesson.name,
              room: lesson.room,
              periodNumber: index + 1,
              colorValue: lesson.colorValue,
              memo: lesson.memo,
              teacher: lesson.teacher,
              belongings: lesson.belongings,
              courseId: lesson.courseId,
              lessonId: lesson.lessonId,
            ),
      ];
    }

    setState(() {
      for (final entry in updatedByDay.entries) {
        _replaceLessons(entry.key, entry.value);
      }
    });

    try {
      await LessonRepository.updateWeeklyLessonPeriods(
        lessonsByDay: updatedByDay,
      );
      if (!mounted) return;

      HomeWidgetService.refreshInBackground();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        for (final entry in originalByDay.entries) {
          _replaceLessons(entry.key, entry.value);
        }
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('授業の順序変更に失敗しました: $error')));
    }
  }

  Future<void> _confirmDeleteLesson({
    required String weekday,
    required Lesson lesson,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('授業を削除'),
        content: Text(
          '「${lesson.name}」を時間割から削除しますか？\n'
          '他の時間割や課題で使われていない場合は、登録済み科目からも削除されます。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final lessons = LessonData.lessonsByDay[weekday]!;
    final index = lessons.indexOf(lesson);
    if (index == -1) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      lessons.remove(lesson);
    });

    try {
      await LessonRepository.deleteLesson(lesson: lesson);
      HomeWidgetService.refreshInBackground();
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        lessons.insert(index.clamp(0, lessons.length).toInt(), lesson);
      });
      messenger?.showSnackBar(SnackBar(content: Text('授業の削除に失敗しました: $error')));
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        lessons.insert(index.clamp(0, lessons.length).toInt(), lesson);
      });
      messenger?.showSnackBar(SnackBar(content: Text('授業の削除に失敗しました: $error')));
    }
  }

  Future<void> _showLessonDialog(
    int periodNumber, {
    required String weekday,
    Lesson? lesson,
  }) async {
    final result = await showDialog<Lesson>(
      context: context,
      builder: (_) =>
          _EditLessonDialog(periodNumber: periodNumber, lesson: lesson),
    );

    if (result == null) return;

    try {
      if (lesson == null) {
        final saved = await LessonRepository.addLesson(
          termId: LessonRepository.activeTermId,
          weekday: weekday,
          lesson: result,
        );

        if (!mounted) return;
        setState(() {
          LessonData.lessonsByDay[weekday]!.add(saved);
        });
      } else {
        await LessonRepository.updateLesson(weekday: weekday, lesson: result);

        if (!mounted) return;
        setState(() {
          final lessons = LessonData.lessonsByDay[weekday]!;
          final lessonIndex = lessons.indexOf(lesson);
          if (lessonIndex != -1) {
            lessons[lessonIndex] = result;
          }
        });
      }

      HomeWidgetService.refreshInBackground();
    } on Exception catch (error) {
      if (!mounted) return;
      final action = lesson == null ? '登録' : '更新';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('授業の$actionに失敗しました: $error')));
    }
  }

  Widget _buildWeeklyView(BuildContext context) {
    final theme = Theme.of(context);
    final lessonsByDayAndPeriod = {
      for (final day in _days)
        day: {
          for (final lesson in LessonData.lessonsByDay[day]!)
            lesson.periodNumber: lesson,
        },
    };
    final periodCount = _weeklyPeriodCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final minimumWidth = 46 + _days.length * 58.0;
          final gridWidth = availableWidth < minimumWidth
              ? minimumWidth
              : availableWidth;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: gridWidth,
              height: constraints.maxHeight,
              child: Column(
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 46,
                        child: _weeklyHeaderCell(context, ''),
                      ),
                      for (final day in _days)
                        Expanded(child: _weeklyHeaderCell(context, day)),
                    ],
                  ),
                  Expanded(
                    child: ReorderableListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: periodCount,
                      buildDefaultDragHandles: false,
                      onReorderItem: (oldIndex, newIndex) {
                        _reorderWeeklyPeriods(
                          oldIndex: oldIndex,
                          newIndex: newIndex,
                        );
                      },
                      itemBuilder: (context, index) {
                        final period = index + 1;
                        return Container(
                          key: ValueKey('weekly-period-$period'),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: theme.colorScheme.surface,
                                width: 3,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 46,
                                child: Tooltip(
                                  message: 'ドラッグして週全体の時限を並べ替え',
                                  child: ReorderableDragStartListener(
                                    index: index,
                                    child: _weeklyPeriodCell(context, period),
                                  ),
                                ),
                              ),
                              for (final day in _days)
                                Expanded(
                                  child: _weeklyLessonActionCell(
                                    context,
                                    day,
                                    period,
                                    lessonsByDayAndPeriod[day]![period],
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _weeklyLessonActionCell(
    BuildContext context,
    String weekday,
    int periodNumber,
    Lesson? lesson,
  ) {
    return InkWell(
      onTap: () =>
          _showLessonDialog(periodNumber, weekday: weekday, lesson: lesson),
      onLongPress: lesson == null
          ? null
          : () => _confirmDeleteLesson(weekday: weekday, lesson: lesson),
      child: _weeklyLessonCell(context, lesson),
    );
  }

  Widget _weeklyHeaderCell(BuildContext context, String label) {
    return SizedBox(
      height: 44,
      child: Center(
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _weeklyPeriodCell(BuildContext context, int period) {
    final time = _periodTimes[period];
    return SizedBox(
      height: 68,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$period',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (time != null)
              Text(
                _formatPeriodTimeLabel(time),
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(fontSize: 8, height: 1.1),
              ),
            Icon(
              Icons.drag_handle,
              size: 12,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ],
        ),
      ),
    );
  }

  String _formatPeriodTimeLabel(String time) {
    final parts = time.split(RegExp(r'[-～〜~]'));
    if (parts.length < 2) return time;
    return '${parts.first.trim()}\n${parts[1].trim()}';
  }

  Widget _weeklyLessonCell(BuildContext context, Lesson? lesson) {
    final theme = Theme.of(context);
    final colorValue = lesson?.colorValue;
    const defaultColors = [
      Color(0xFFDCEDE8),
      Color(0xFFF3DFE8),
      Color(0xFFFFE7D6),
      Color(0xFFDDEAF6),
      Color(0xFFFFF1C9),
      Color(0xFFE8E1F4),
    ];
    final subjectColor = colorValue == null
        ? lesson == null
              ? theme.colorScheme.surfaceContainerHighest
              : defaultColors[lesson.name.codeUnits.fold<int>(
                      0,
                      (sum, code) => sum + code,
                    ) %
                    defaultColors.length]
        : Color(colorValue).withValues(alpha: 0.18);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: subjectColor,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: lesson == null
            ? Center(
                child: Icon(
                  Icons.add,
                  size: 16,
                  color: theme.colorScheme.outlineVariant,
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    lesson.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (lesson.room.trim().isNotEmpty)
                    Text(
                      lesson.room,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(fontSize: 8),
                    ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ActiveTermAction(
          onTermSelected: widget.onTermSelected ?? (_) async {},
          labelStyle: const TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          if (Platform.isAndroid)
            IconButton(
              onPressed: _importTimetable,
              tooltip: '画像から時間割を取り込む',
              icon: const Icon(Icons.image_search_outlined),
            ),
        ],
      ),
      body: _days.isEmpty
          ? const Center(child: Text('授業がある曜日を設定してください'))
          : _buildWeeklyView(context),
    );
  }
}

class _EditLessonDialog extends StatefulWidget {
  const _EditLessonDialog({required this.periodNumber, this.lesson});

  final int periodNumber;
  final Lesson? lesson;

  @override
  State<_EditLessonDialog> createState() => _EditLessonDialogState();
}

class _EditLessonDialogState extends State<_EditLessonDialog> {
  static const _lessonColors = <String, Color>{
    '赤': Color(0xFFE57373),
    '橙': Color(0xFFFFB74D),
    '黄': Color(0xFFFFD54F),
    '緑': Color(0xFF81C784),
    '青': Color(0xFF64B5F6),
    '紫': Color(0xFF9575CD),
    '桃': Color(0xFFF06292),
  };

  final _formKey = GlobalKey<FormState>();
  late String? _selectedSubject = widget.lesson?.name;
  String? _subjectError;
  late final TextEditingController _roomController = TextEditingController(
    text: widget.lesson?.room ?? '',
  );
  late final TextEditingController _teacherController = TextEditingController(
    text: widget.lesson?.teacher ?? '',
  );
  late final TextEditingController _memoController = TextEditingController(
    text: widget.lesson?.memo ?? '',
  );
  late final TextEditingController _belongingsController =
      TextEditingController(text: widget.lesson?.belongings ?? '');
  late int? _selectedColorValue = widget.lesson?.colorValue;
  late bool _detailsExpanded =
      (widget.lesson?.room.trim().isNotEmpty ?? false) ||
      widget.lesson?.colorValue != null ||
      (widget.lesson?.teacher.trim().isNotEmpty ?? false) ||
      (widget.lesson?.memo.trim().isNotEmpty ?? false) ||
      (widget.lesson?.belongings.trim().isNotEmpty ?? false);

  @override
  void dispose() {
    _roomController.dispose();
    _teacherController.dispose();
    _memoController.dispose();
    _belongingsController.dispose();
    super.dispose();
  }

  void _save() {
    final subject = _selectedSubject?.trim();
    if (subject == null || subject.isEmpty) {
      final formIsValid = _formKey.currentState?.validate() ?? true;
      if (formIsValid) {
        setState(() => _subjectError = '科目を選択してください。');
      }
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(
      context,
      Lesson(
        name: subject,
        room: _roomController.text.trim(),
        periodNumber: widget.periodNumber,
        colorValue: _selectedColorValue,
        memo: _memoController.text.trim(),
        teacher: _teacherController.text.trim(),
        belongings: _belongingsController.text.trim(),
        courseId: widget.lesson?.courseId,
        lessonId: widget.lesson?.lessonId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.periodNumber}限目を編集'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SubjectDropdownField(
                termId: LessonRepository.activeTermId,
                initialValue: _selectedSubject,
                label: '科目（必須）',
                validator: (subject) => subject == null ? '科目を選択してください' : null,
                onChanged: (subject) {
                  setState(() {
                    _selectedSubject = subject;
                    _subjectError = null;
                  });
                },
              ),
              if (_subjectError != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, left: 12),
                    child: Text(
                      _subjectError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() => _detailsExpanded = !_detailsExpanded);
                  },
                  icon: Icon(
                    _detailsExpanded ? Icons.expand_less : Icons.expand_more,
                  ),
                  label: Text(_detailsExpanded ? '詳細を閉じる' : '詳細'),
                ),
              ),
              if (_detailsExpanded) ...[
                TextFormField(
                  controller: _roomController,
                  decoration: const InputDecoration(
                    labelText: '教室',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '授業カラー',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('なし'),
                      selected: _selectedColorValue == null,
                      onSelected: (_) {
                        setState(() => _selectedColorValue = null);
                      },
                    ),
                    for (final entry in _lessonColors.entries)
                      ChoiceChip(
                        avatar: CircleAvatar(
                          radius: 8,
                          backgroundColor: entry.value,
                        ),
                        label: Text(entry.key),
                        selected: _selectedColorValue == entry.value.toARGB32(),
                        onSelected: (_) {
                          setState(
                            () => _selectedColorValue = entry.value.toARGB32(),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _teacherController,
                  decoration: const InputDecoration(
                    labelText: '担当教員',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _memoController,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'メモ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _belongingsController,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '持ち物',
                    hintText: '例：教科書、ノート',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        ElevatedButton(onPressed: _save, child: const Text('保存')),
      ],
    );
  }
}
