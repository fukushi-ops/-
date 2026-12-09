import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:my_app/screens/main_screen.dart';
import 'package:my_app/screens/task/learning_history_screen.dart';
import 'package:my_app/screens/task/task_data.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ja_JP');
  });

  tearDown(() {
    TaskData.tasks = [];
  });

  testWidgets('自己評価の推移・科目別集計・評価別振り返りを表示する', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    TaskData.tasks = List.generate(
      7,
      (index) => Task(
        title: '課題$index',
        subject: '数学',
        deadline: '2026-11-${(index + 1).toString().padLeft(2, '0')}',
        isDone: true,
        reflectionScore: index % 5 + 1,
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: LearningHistoryScreen()));

    expect(find.text('自己評価の推移'), findsOneWidget);
    expect(find.text('科目別集計'), findsOneWidget);
    expect(find.text('🌟 良かった課題'), findsOneWidget);
    expect(find.text('改善できる課題'), findsOneWidget);
    expect(find.text('課題履歴（7件）'), findsNothing);
    expect(find.text('課題の締切日順に表示しています。'), findsOneWidget);
  });

  testWidgets('高評価と低評価の課題に自己評価と振り返りを表示する', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    TaskData.tasks = [
      Task(
        title: 'Webアプリ制作',
        subject: '情報',
        deadline: '2026-11-20',
        isDone: true,
        reflectionScore: 5,
        reflectionGoodPoint: '計画的に進められた',
        reflectionImprovement: '期限前に提出できた',
      ),
      Task(
        title: 'レポート作成',
        subject: '国語',
        deadline: '2026-11-21',
        isDone: true,
        reflectionScore: 2,
        reflectionLearned: '構成を先に考えることが必要',
      ),
      Task(
        title: '中間評価の課題',
        subject: '数学',
        deadline: '2026-11-22',
        isDone: true,
        reflectionScore: 3,
        reflectionGoodPoint: '中間評価なので分類されない',
      ),
    ];

    await tester.pumpWidget(const MaterialApp(home: LearningHistoryScreen()));

    expect(find.text(' 良かった課題'), findsOneWidget);
    expect(find.text('改善できる課題'), findsOneWidget);
    expect(find.text('Webアプリ制作'), findsOneWidget);
    expect(find.text('自己評価：5 / 5'), findsOneWidget);
    expect(find.textContaining('計画的に進められた'), findsOneWidget);
    expect(find.textContaining('期限前に提出できた'), findsOneWidget);
    expect(find.text('レポート作成'), findsOneWidget);
    expect(find.text('自己評価：2 / 5'), findsOneWidget);
    expect(find.textContaining('構成を先に考えることが必要'), findsOneWidget);
    expect(find.text('中間評価の課題'), findsNothing);
  });

  testWidgets('評価が未記録の場合はグラフの案内を表示する', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    TaskData.tasks = [
      Task(title: '未評価の課題', subject: '国語', deadline: '2026-11-20'),
    ];

    await tester.pumpWidget(const MaterialApp(home: LearningHistoryScreen()));

    expect(find.text('自己評価を記録すると、ここに推移が表示されます。'), findsOneWidget);
  });

  testWidgets('課題を削除すると学習分析にも反映される', (tester) async {
    final task = Task(title: '削除する課題', subject: '国語', deadline: '2026-11-20');
    TaskData.tasks = [task];

    await tester.pumpWidget(const MaterialApp(home: LearningHistoryScreen()));
    expect(find.text('国語'), findsOneWidget);

    TaskData.removeTask(task);
    await tester.pumpAndSettle();

    expect(find.text('まだ課題がありません'), findsOneWidget);
    expect(find.text('国語'), findsNothing);
  });

  testWidgets('ホームの設定ボタンから登録案内を開き、時間割や課題へ移動できる', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    TaskData.tasks = [
      Task(
        title: '振り返り済み',
        subject: '情報',
        deadline: '2026-11-20',
        reflectionScore: 4,
      ),
    ];

    await tester.pumpWidget(
      const MaterialApp(home: MainScreen(userName: 'テスト')),
    );
    expect(
      find.descendant(
        of: find.byType(BottomNavigationBar),
        matching: find.text('設定'),
      ),
      findsNothing,
    );
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    expect(find.text('登録はこの順番がおすすめです'), findsOneWidget);

    await tester.tap(find.text('時間割を作成'));
    await tester.pumpAndSettle();
    expect(find.text('授業一覧'), findsOneWidget);

    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();
    expect(find.text('学習履歴'), findsOneWidget);
    expect(find.text('課題履歴（1件）'), findsNothing);

    await tester.tap(find.text('課題').last);
    await tester.pumpAndSettle();
    expect(find.text('課題一覧'), findsOneWidget);
  });
}
