import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/repository/lesson_repository.dart';
import '../../data/repository/subject_repository.dart';
import '../../services/home_widget_service.dart';
import '../../widgets/subject_dropdown_field.dart';
import 'lesson_data.dart';
import 'timetable_import_review_screen.dart';
import 'timetable_ocr_service.dart';

class ClassScreen extends StatefulWidget {
  const ClassScreen({super.key});

  @override
  State<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends State<ClassScreen> {
  static const _days = ["月", "火", "水", "木", "金", "土", "日"];
  String selectedDay = "月";
  bool _isWeeklyView = true;
  final Map<String, int> _visiblePeriodCounts = {};

  int get _visiblePeriodCount {
    final lessons = LessonData.lessonsByDay[selectedDay]!;
    final savedCount = lessons.fold<int>(
      0,
      (max, lesson) => lesson.periodNumber > max ? lesson.periodNumber : max,
    );
    final visibleCount =
        _visiblePeriodCounts[selectedDay] ?? LessonRepository.dailyMaxPeriods;
    return savedCount > visibleCount ? savedCount : visibleCount;
  }

  void _addPeriodBox() {
    setState(() {
      _visiblePeriodCounts[selectedDay] = _visiblePeriodCount + 1;
    });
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

  Future<void> _editLesson(Lesson lesson) {
    return _showLessonDialog(lesson.periodNumber, lesson: lesson);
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

  Future<void> _reorderPeriods({
    required int oldIndex,
    required int newIndex,
    required List<Lesson?> periods,
  }) async {
    if (oldIndex == newIndex) return;

    final weekday = selectedDay;
    final reorderedPeriods = List<Lesson?>.of(periods);
    final movedPeriod = reorderedPeriods.removeAt(oldIndex);
    reorderedPeriods.insert(newIndex, movedPeriod);

    final updatedLessons = <Lesson>[];
    for (var index = 0; index < reorderedPeriods.length; index++) {
      final lesson = reorderedPeriods[index];
      if (lesson == null) continue;

      updatedLessons.add(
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
      );
    }

    final originalLessons = List<Lesson>.of(LessonData.lessonsByDay[weekday]!);
    setState(() {
      _replaceLessons(weekday, updatedLessons);
    });

    try {
      await LessonRepository.updateLessonPeriods(
        weekday: weekday,
        lessons: updatedLessons,
      );
      if (!mounted) return;

      HomeWidgetService.refreshInBackground();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _replaceLessons(weekday, originalLessons);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('授業の順序変更に失敗しました: $error')));
    }
  }

  Future<void> _confirmDeleteEmptyPeriod({
    required int periodNumber,
    required List<Lesson?> periods,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('空欄の限目を削除'),
        content: Text('$selectedDay曜日の$periodNumber限目を削除しますか？'),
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
    await _deleteEmptyPeriod(periodNumber: periodNumber, periods: periods);
  }

  Future<void> _confirmDeleteLesson({
    required String weekday,
    required Lesson lesson,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('授業を削除'),
        content: Text('「${lesson.name}」を時間割から削除しますか？'),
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

  Future<void> _deleteEmptyPeriod({
    required int periodNumber,
    required List<Lesson?> periods,
  }) async {
    final weekday = selectedDay;
    final previousCount = _visiblePeriodCount;
    final remainingPeriods = List<Lesson?>.of(periods)
      ..removeAt(periodNumber - 1);
    final updatedLessons = <Lesson>[];

    for (var index = 0; index < remainingPeriods.length; index++) {
      final lesson = remainingPeriods[index];
      if (lesson == null) continue;

      updatedLessons.add(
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
      );
    }

    final originalLessons = List<Lesson>.of(LessonData.lessonsByDay[weekday]!);
    setState(() {
      _visiblePeriodCounts[weekday] = previousCount - 1;
      _replaceLessons(weekday, updatedLessons);
    });

    try {
      await LessonRepository.updateLessonPeriods(
        weekday: weekday,
        lessons: updatedLessons,
      );
      if (!mounted) return;

      HomeWidgetService.refreshInBackground();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _visiblePeriodCounts[weekday] = previousCount;
        _replaceLessons(weekday, originalLessons);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('空欄の限目を削除できませんでした: $error')));
    }
  }

  Future<void> _showLessonDialog(int periodNumber, {Lesson? lesson}) async {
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
          weekday: selectedDay,
          lesson: result,
        );

        if (!mounted) return;
        setState(() {
          LessonData.lessonsByDay[selectedDay]!.add(saved);
        });
      } else {
        await LessonRepository.updateLesson(
          weekday: selectedDay,
          lesson: result,
        );

        if (!mounted) return;
        setState(() {
          final lessons = LessonData.lessonsByDay[selectedDay]!;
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
    final periodCount = LessonData.lessonsByDay.values.fold<int>(
      LessonRepository.dailyMaxPeriods,
      (maxPeriod, lessons) => lessons.fold<int>(
        maxPeriod,
        (maxPeriod, lesson) =>
            lesson.periodNumber > maxPeriod ? lesson.periodNumber : maxPeriod,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: SizedBox(
            width: constraints.maxWidth - 24,
            child: Table(
              border: TableBorder.all(
                color: theme.colorScheme.outlineVariant,
                width: 0.7,
              ),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: {
                0: const FixedColumnWidth(36),
                for (var column = 1; column <= _days.length; column++)
                  column: const FlexColumnWidth(),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                  ),
                  children: [
                    _weeklyHeaderCell(context, '時限'),
                    for (final day in _days)
                      InkWell(
                        onTap: () => _selectDay(day),
                        child: _weeklyHeaderCell(context, day),
                      ),
                  ],
                ),
                for (var period = 1; period <= periodCount; period++)
                  TableRow(
                    children: [
                      _weeklyPeriodCell(context, period),
                      for (final day in _days)
                        _weeklyLessonActionCell(
                          context,
                          day,
                          lessonsByDayAndPeriod[day]![period],
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _weeklyLessonActionCell(
    BuildContext context,
    String weekday,
    Lesson? lesson,
  ) {
    return InkWell(
      onTap: () => _selectDay(weekday),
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
    return SizedBox(
      height: 56,
      child: Center(
        child: Text(
          '$period限',
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _weeklyLessonCell(BuildContext context, Lesson? lesson) {
    final theme = Theme.of(context);
    final colorValue = lesson?.colorValue;
    return Container(
      height: 56,
      color: colorValue == null
          ? null
          : Color(colorValue).withValues(alpha: 0.18),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Center(
          child: Text(
            lesson?.name ?? '—',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: lesson == null ? theme.colorScheme.outline : null,
            ),
          ),
        ),
      ),
    );
  }

  void _selectDay(String day) {
    setState(() {
      selectedDay = day;
      _isWeeklyView = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lessons = LessonData.lessonsByDay[selectedDay]!;
    final sortedLessons = List.of(lessons)
      ..sort((a, b) => a.periodNumber.compareTo(b.periodNumber));
    final lessonByPeriod = {
      for (final lesson in sortedLessons) lesson.periodNumber: lesson,
    };
    final visiblePeriodCount = _visiblePeriodCount;
    final periods = List<Lesson?>.generate(
      visiblePeriodCount,
      (index) => lessonByPeriod[index + 1],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('時間割'),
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('週表示')),
                ButtonSegment(value: false, label: Text('日別表示')),
              ],
              selected: {_isWeeklyView},
              onSelectionChanged: (selection) {
                setState(() {
                  _isWeeklyView = selection.first;
                });
              },
            ),
          ),
          if (!_isWeeklyView)
            SizedBox(
              height: 64,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: _days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final day = _days[index];
                  return ChoiceChip(
                    label: Text('$day曜日'),
                    selected: selectedDay == day,
                    onSelected: (_) {
                      setState(() {
                        selectedDay = day;
                      });
                    },
                  );
                },
              ),
            ),
          Expanded(
            child: _isWeeklyView
                ? _buildWeeklyView(context)
                : visiblePeriodCount == 0
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 48,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '$selectedDay曜日の授業はありません',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text('＋ボタンから授業を登録できます'),
                      ],
                    ),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: visiblePeriodCount,
                    buildDefaultDragHandles: false,
                    onReorderItem: (oldIndex, newIndex) => _reorderPeriods(
                      oldIndex: oldIndex,
                      newIndex: newIndex,
                      periods: periods,
                    ),
                    itemBuilder: (context, index) {
                      final periodNumber = index + 1;
                      final lesson = periods[index];
                      if (lesson == null) {
                        return Card(
                          key: ValueKey('empty-period-$periodNumber'),
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: CircleAvatar(
                              radius: 60,
                              child: Text(
                                '$periodNumber\n限目',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            title: const Text('授業を登録'),
                            trailing: ReorderableDragStartListener(
                              index: index,
                              child: const Tooltip(
                                message: 'ドラッグして順序を変更',
                                child: Icon(Icons.drag_handle),
                              ),
                            ),
                            onTap: () => _showLessonDialog(periodNumber),
                            onLongPress: () => _confirmDeleteEmptyPeriod(
                              periodNumber: periodNumber,
                              periods: periods,
                            ),
                          ),
                        );
                      }

                      return Card(
                        key: ObjectKey(lesson),
                        margin: const EdgeInsets.only(bottom: 12),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          leading: CircleAvatar(
                            radius: 60,
                            child: Text(
                              '$periodNumber\n限目',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                height: 1.1,
                              ),
                            ),
                          ),
                          title: Text(
                            lesson.name,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (lesson.room.trim().isNotEmpty)
                                  _LessonDetail(
                                    icon: Icons.meeting_room_outlined,
                                    text: '${lesson.room}教室',
                                  ),
                                if (lesson.teacher.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  _LessonDetail(
                                    icon: Icons.person_outline,
                                    text: lesson.teacher,
                                  ),
                                ],
                                if (lesson.memo.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  _LessonDetail(
                                    icon: Icons.notes_outlined,
                                    text: lesson.memo,
                                  ),
                                ],
                                if (lesson.belongings.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  _LessonDetail(
                                    icon: Icons.backpack_outlined,
                                    text: lesson.belongings,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          trailing: ReorderableDragStartListener(
                            index: index,
                            child: const Tooltip(
                              message: 'ドラッグして順序を変更',
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                          onTap: () => _editLesson(lesson),
                          onLongPress: () => _confirmDeleteLesson(
                            weekday: selectedDay,
                            lesson: lesson,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: _isWeeklyView
          ? null
          : FloatingActionButton(
              heroTag: 'addLessonFab',
              onPressed: _addPeriodBox,
              child: const Icon(Icons.add),
            ),
    );
  }
}

class _LessonDetail extends StatelessWidget {
  const _LessonDetail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Theme.of(context).colorScheme.secondary),
        const SizedBox(width: 6),
        Expanded(child: Text(text)),
      ],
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
