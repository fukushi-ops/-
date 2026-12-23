import SwiftUI
import WidgetKit

private enum WidgetSettings {
    static let kind = "TimetableHomeWidget"
    static let appGroupID = "YOUR_APP_GROUP_ID"
}

private struct TimetableEntry: TimelineEntry {
    let date: Date
    let weekday: String
    let lessonNames: [String]
    let hasLessons: Bool
    let taskLines: [String]
}

private struct TimetableProvider: TimelineProvider {
    private let weekdays = ["日", "月", "火", "水", "木", "金", "土"]

    func placeholder(in context: Context) -> TimetableEntry {
        TimetableEntry(
            date: Date(),
            weekday: "月",
            lessonNames: ["国語", "数学", "英語", "空き", "理科", "空き"],
            hasLessons: true,
            taskLines: ["あと2日 レポート", "今日まで 数学課題"]
        )
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping (TimetableEntry) -> Void
    ) {
        completion(makeEntry(for: Date()))
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<TimetableEntry>) -> Void
    ) {
        let now = Date()
        let entry = makeEntry(for: now)
        let nextUpdate = Calendar.current.date(
            byAdding: .hour,
            value: 1,
            to: now
        ) ?? now.addingTimeInterval(3600)

        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func makeEntry(for date: Date) -> TimetableEntry {
        let weekdayIndex = Calendar.current.component(.weekday, from: date)
        let weekday = weekdays[weekdayIndex - 1]
        let (lessonNames, hasLessons) = readLessons(for: weekday)

        return TimetableEntry(
            date: date,
            weekday: weekday,
            lessonNames: lessonNames,
            hasLessons: hasLessons,
            taskLines: readTasks(for: date)
        )
    }

    private func readLessons(for weekday: String) -> ([String], Bool) {
        var names = Array(repeating: "空き", count: 6)
        guard
            let json = UserDefaults(suiteName: WidgetSettings.appGroupID)?
                .string(forKey: "widget_lessons"),
            let data = json.data(using: .utf8),
            let value = try? JSONSerialization.jsonObject(with: data),
            let schedule = value as? [String: [[String: String]]],
            let lessons = schedule[weekday]
        else {
            return (names, false)
        }

        var hasLessons = false
        for lesson in lessons {
            guard
                let name = lesson["name"],
                let time = lesson["time"],
                let period = Int(time.filter { $0.isNumber }),
                (1...6).contains(period)
            else {
                continue
            }

            names[period - 1] = name
            hasLessons = true
        }

        return (names, hasLessons)
    }

    private func readTasks(for date: Date) -> [String] {
        guard
            let json = UserDefaults(suiteName: WidgetSettings.appGroupID)?
                .string(forKey: "widget_tasks"),
            let data = json.data(using: .utf8),
            let value = try? JSONSerialization.jsonObject(with: data),
            let tasks = value as? [[String: String]]
        else {
            return ["課題なし"]
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.timeZone = TimeZone.current
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let upcomingTasks = tasks.compactMap { task -> (String, Int)? in
            guard
                let title = task["title"],
                let deadlineText = task["deadline"],
                let deadline = dateFormatter.date(from: deadlineText)
            else {
                return nil
            }

            let dueDay = calendar.startOfDay(for: deadline)
            guard let daysRemaining = calendar.dateComponents(
                [.day],
                from: today,
                to: dueDay
            ).day else {
                return nil
            }

            return (title, daysRemaining)
        }
        .sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 < $1.1 }
        .prefix(2)
        .map { task -> String in
            let (title, daysRemaining) = task
            switch daysRemaining {
            case let days where days > 0:
                return "あと\(days)日 \(title)"
            case 0:
                return "今日まで \(title)"
            default:
                return "期限超過\(-daysRemaining)日 \(title)"
            }
        }

        return upcomingTasks.isEmpty ? ["課題なし"] : upcomingTasks
    }
}

private struct TimetableWidgetView: View {
    @Environment(\.widgetFamily) private var family

    let entry: TimetableEntry

    var body: some View {
        VStack(spacing: 0) {
            Text("\(entry.weekday)曜日")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)

            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(height: 1)
                .padding(.top, family == .systemMedium ? 6 : 8)
                .padding(.bottom, 6)

            if family == .systemMedium {
                mediumContent
            } else {
                smallContent
            }
        }
        .padding(family == .systemMedium ? 8 : 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.20, blue: 0.29),
                    Color(red: 0.09, green: 0.13, blue: 0.19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private var smallContent: some View {
        Group {
            if entry.hasLessons {
                lessonRows(numberWidth: 24, fontSize: 10)
            } else {
                Text("今日は授業がありません")
                    .font(.system(size: 11))
                    .foregroundColor(Color(red: 0.72, green: 0.78, blue: 0.86))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var mediumContent: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text("今日の授業")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(red: 0.72, green: 0.82, blue: 1))

                if entry.hasLessons {
                    lessonRows(numberWidth: 18, fontSize: 8)
                } else {
                    Text("今日は授業がありません")
                        .font(.system(size: 10))
                        .foregroundColor(Color(red: 0.72, green: 0.78, blue: 0.86))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.white.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 7) {
                Text("未提出課題")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(red: 1, green: 0.82, blue: 0.60))

                ForEach(Array(entry.taskLines.prefix(2).enumerated()), id: \.offset) { item in
                    Text(item.element)
                        .font(.system(size: 11))
                        .foregroundColor(Color(red: 0.95, green: 0.96, blue: 0.99))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.white.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private func lessonRows(numberWidth: CGFloat, fontSize: CGFloat) -> some View {
        let rowHeight: CGFloat = fontSize <= 8 ? 9 : 13
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<6, id: \.self) { index in
                HStack(spacing: 4) {
                    Text("\(index + 1)")
                        .font(.system(size: fontSize, weight: .bold))
                        .foregroundColor(periodColor(index))
                        .frame(width: numberWidth, alignment: .center)

                    Text(entry.lessonNames[index])
                        .font(.system(size: fontSize))
                        .foregroundColor(Color(red: 0.95, green: 0.96, blue: 0.99))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, height: rowHeight, alignment: .leading)
            }
        }
    }

    private func periodColor(_ index: Int) -> Color {
        let colors = [
            Color(red: 1, green: 0.54, blue: 0.50),
            Color(red: 1, green: 0.72, blue: 0.30),
            Color(red: 1, green: 0.88, blue: 0.33),
            Color(red: 0.68, green: 0.84, blue: 0.50),
            Color(red: 0.31, green: 0.76, blue: 0.97),
            Color(red: 0.73, green: 0.41, blue: 0.78)
        ]
        return colors[index]
    }
}

@main
struct TimetableHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: WidgetSettings.kind,
            provider: TimetableProvider()
        ) { entry in
            TimetableWidgetView(entry: entry)
        }
        .configurationDisplayName("今日の時間割")
        .description("今日の授業と締切の近い課題を表示します。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}