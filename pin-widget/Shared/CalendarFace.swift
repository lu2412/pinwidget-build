// 日历小组件的脸（v3.38 新增，v3.41 方案一布局，v3.42 抽到 Shared 供主 App 预览复用）：
// 左日期+农历+节假日倒计时，右整月日历（周一开头、周末红字、今天红圈）。
// v3.52 用户令删中间竖分割线与左栏横分割线，月历格加休/班标记。
import SwiftUI

/// 法定节假日倒计时：只算节日当天，不算调休放假安排。
/// 固定日期直接取；农历节日用系统 Chinese calendar 按农历年月日换算，不写死年份表；
/// 清明用节气近似公式（21 世纪：[Y*0.2422+4.81]-[Y/4]，Y 为年份后两位），
/// 个别年份可能差一天，属近似。
enum Holidays {
    struct Day { let name: String; let date: Date }

    /// 最近一个还没过的节日（今天就是节日时 days 为 0）。同日多个节日名字并列。
    static func next(from day: Date) -> (names: String, days: Int)? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: day)
        var all: [Day] = []
        let year = cal.component(.year, from: today)
        for y in (year - 1)...(year + 1) {
            for (name, month, d) in [("元旦", 1, 1), ("劳动节", 5, 1), ("国庆", 10, 1)] {
                if let date = cal.date(from: DateComponents(year: y, month: month, day: d)) {
                    all.append(Day(name: name, date: date))
                }
            }
            // 清明近似：4 月 4/5 日
            let yy = y % 100
            let qingming = Int(Double(yy) * 0.2422 + 4.81) - yy / 4
            if let date = cal.date(from: DateComponents(year: y, month: 4, day: qingming)) {
                all.append(Day(name: "清明", date: date))
            }
        }
        // 农历节日：以今天的农历年为基准，前后各一年换算，足够覆盖最近一个
        let lunar = Calendar(identifier: .chinese)
        let lunarYear = lunar.component(.year, from: today)
        for y in (lunarYear - 1)...(lunarYear + 1) {
            for (name, month, d) in [("春节", 1, 1), ("端午", 5, 5), ("中秋", 8, 15)] {
                var c = DateComponents(year: y, month: month, day: d)
                c.isLeapMonth = false
                if let date = lunar.date(from: c) {
                    all.append(Day(name: name, date: cal.startOfDay(for: date)))
                }
            }
        }
        let upcoming = all.filter { $0.date >= today }.sorted { $0.date < $1.date }
        guard let first = upcoming.first else { return nil }
        let names = upcoming.filter { $0.date == first.date }.map(\.name).joined(separator: "、")
        let days = cal.dateComponents([.day], from: today, to: first.date).day ?? 0
        return (names, days)
    }
}

/// 休/班标记（v3.52）：国务院办公厅 2026、2027 年放假安排写死，
/// 2028 年以后无数据不标记、不猜。放假标「休」、调休补班标「班」。
enum WorkCalendar {
    enum Mark { case rest, work }

    /// 放假区间（年, 月, 起日, 止日）。
    private static let restRanges: [(Int, Int, Int, Int)] = [
        // 2026：元旦、春节、清明、劳动节、端午、中秋、国庆
        (2026, 1, 1, 3), (2026, 2, 15, 23), (2026, 4, 4, 6), (2026, 5, 1, 5),
        (2026, 6, 19, 21), (2026, 9, 25, 27), (2026, 10, 1, 7),
        // 2027：元旦、春节、清明、劳动节、端午、中秋、国庆
        (2027, 1, 1, 3), (2027, 2, 5, 13), (2027, 4, 3, 5), (2027, 5, 1, 5),
        (2027, 6, 9, 9), (2027, 9, 15, 15), (2027, 10, 1, 7),
    ]

    /// 调休补班日（年, 月, 日）。
    private static let workDays: [(Int, Int, Int)] = [
        (2026, 1, 4), (2026, 2, 14), (2026, 2, 28),
        (2026, 5, 9), (2026, 9, 20), (2026, 10, 10),
        (2027, 1, 31), (2027, 2, 14), (2027, 5, 8),
        (2027, 9, 26), (2027, 10, 9),
    ]

    static func mark(year: Int, month: Int, day: Int) -> Mark? {
        if workDays.contains(where: { $0 == (year, month, day) }) { return .work }
        if restRanges.contains(where: { $0.0 == year && $0.1 == month && day >= $0.2 && day <= $0.3 }) {
            return .rest
        }
        return nil
    }
}

/// 日历组件的脸：组件与主 App 预览共用同一份。
struct CalendarFaceView: View {
    let look: Look
    var showSeconds = true
    var showLunar = true
    var showHoliday = true
    var date = Date.now
    var big = false   // 中号 false，大号/超大号 true
    var flat = false  // 系统重着色（透明/染色图标样式）时去掉阴影

    private var ink: Color { look.ink == .white ? .white : .black }
    private var glow: Color {
        if flat { return .clear }
        return look.ink == .white ? .black.opacity(0.35) : .white.opacity(0.35)
    }
    private var weight: Font.Weight { [.light: .light, .regular: .regular, .semibold: .semibold][look.weight]! }
    private var design: Font.Design {
        [.plain: .default, .narrow: .default, .round: .rounded, .serif: .serif, .mono: .monospaced][look.face]!
    }

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: 16) {
                left(width: geo.size.width * 0.48)
                monthGrid
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(ink)
        .fontDesign(design)
        .shadow(color: glow, radius: 1)
        .shadow(color: glow, radius: 7)
    }

    // MARK: 左侧：日期、农历、节假日倒计时

    /// 方案一简约风（v3.41，用户设计图）：大号日期＋周几胶囊 / 农历与带秒时间同行 /
    /// 日历图标＋距离节日＋大号天数。
    /// v3.43 左栏上下撑开（用户真机照片：三行挤上半截、下边空三分之一）：
    /// 日期贴顶、距离行落底与右日历末行对齐，农历秒数在中间由 Spacer 分开；
    /// 关掉任一开关剩余行仍撑开，不塌回顶部。
    private func left(width: CGFloat) -> some View {
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: big ? 8 : 6) {
                Text(dateText)
                    .font(.system(size: big ? 30 : 23, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(weekdayText)
                    .font(.system(size: big ? 14 : 12, weight: .semibold))
                    .padding(.horizontal, big ? 10 : 8).padding(.vertical, 3)
                    .background(Capsule().fill(ink.opacity(0.22)))
                    .lineLimit(1).fixedSize()
            }
            Spacer(minLength: big ? 8 : 5)
            if showLunar || showSeconds {
                HStack(alignment: .firstTextBaseline, spacing: big ? 10 : 8) {
                    if showLunar {
                        Text(lunarText)
                            .font(.system(size: (big ? 16 : 13) * look.scale, weight: .medium)).opacity(0.9)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    if showSeconds {
                        secondsText(size: (big ? 16 : 13) * look.scale).opacity(0.85)
                    }
                }
            }
            Spacer(minLength: big ? 8 : 5)
            if showHoliday {
                Spacer(minLength: big ? 8 : 5)
            }
            if showHoliday, let next = Holidays.next(from: date) {
                HStack(alignment: .bottom, spacing: big ? 6 : 4) {
                    Image(systemName: "calendar")
                        .font(.system(size: big ? 19 : 15, weight: .medium))
                        .padding(.bottom, big ? 5 : 4)
                    if next.days == 0 {
                        Text("今天是\(next.names)")
                            .font(.system(size: big ? 20 : 16, weight: weight))
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .padding(.bottom, big ? 3 : 2)
                    } else {
                        Text("距离\(next.names)")
                            .font(.system(size: big ? 17 : 14, weight: .medium)).opacity(0.9)
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .padding(.bottom, big ? 6 : 4)
                        Text("\(next.days)")
                            .font(.system(size: big ? 38 : 29, weight: .bold)).monospacedDigit()
                            .layoutPriority(1)
                        Text("天").font(.system(size: big ? 16 : 13, weight: .medium))
                            .padding(.bottom, big ? 5 : 3)
                    }
                }
            }
        }
        // 中尺寸左边顶部与右边星期行拉齐（星期字在格内居中，左边下移少许对齐字顶）；
        // v3.43 大小尺寸都上下撑开满高，距离行落底与右日历末行对齐。
        .padding(.top, big ? 0 : 4)
        .frame(width: width)
        .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    /// 带秒时间：从午夜起算的计时文本读作 HH:MM:SS，系统每秒自走，不耗 timeline。
    /// 不给 fixedSize，widget 量不了活文本（启动器同法实证）。
    private func secondsText(size: CGFloat) -> some View {
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return Text(timerInterval: start...end, countsDown: false, showsHours: true)
            .font(.system(size: size, weight: weight)).monospacedDigit().tracking(-size * 0.02)
            .lineLimit(1)
    }

    private var dateText: String {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 1)月\(c.day ?? 1)日"
    }

    private var weekdayText: String {
        let weekday = Calendar.current.component(.weekday, from: date)
        return "周" + ["日", "一", "二", "三", "四", "五", "六"][weekday - 1]
    }

    private var lunarText: String {
        let c = Calendar(identifier: .chinese).dateComponents([.month, .day, .isLeapMonth], from: date)
        let months = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"]
        let days = ["初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
                    "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
                    "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"]
        let month = months[min(max((c.month ?? 1) - 1, 0), 11)]
        let dayName = days[min(max((c.day ?? 1) - 1, 0), 29)]
        return "农历\(c.isLeapMonth == true ? "闰" : "")\(month)\(dayName)"
    }

    // MARK: 右侧：整月日历，周一开头，周末红字，今天红圈白字

    private var monthGrid: some View {
        let cal = Calendar.current
        let first = cal.date(from: cal.dateComponents([.year, .month], from: date)) ?? date
        let dayCount = cal.range(of: .day, in: .month, for: date)?.count ?? 30
        // weekday: 1=周日…7=周六；换成周一开头的位置 0…6
        let lead = (cal.component(.weekday, from: first) + 5) % 7
        let today = cal.component(.day, from: date)
        let year = cal.component(.year, from: date)
        let month = cal.component(.month, from: date)
        let rows = (lead + dayCount + 6) / 7
        return GeometryReader { geo in
            let cellW = geo.size.width / 7
            let cellH = geo.size.height / CGFloat(rows + 1) // 表头加周行
            let font = min(cellW, cellH) * 0.58
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(["一", "二", "三", "四", "五", "六", "日"].enumerated()), id: \.offset) { i, name in
                        Text(name)
                            .font(.system(size: font * 0.85, weight: .medium))
                            .foregroundStyle(i >= 5 ? Color.red : ink.opacity(0.7))
                            .frame(width: cellW, height: cellH)
                    }
                }
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { col in
                            cell(day: row * 7 + col - lead + 1, count: dayCount, today: today,
                                 weekend: col >= 5,
                                 mark: WorkCalendar.mark(year: year, month: month,
                                                          day: row * 7 + col - lead + 1),
                                 size: min(cellW, cellH), font: font)
                                .frame(width: cellW, height: cellH)
                        }
                    }
                }
            }
        }
    }

    /// 休/班小字：日期右上角极小字，放假红「休」、补班蓝灰「班」。
    @ViewBuilder
    private func markBadge(_ mark: WorkCalendar.Mark?) -> some View {
        if let mark {
            Text(mark == .rest ? "休" : "班")
                .font(.system(size: 7, weight: .semibold))
                .foregroundStyle(mark == .rest ? Color.red
                                              : Color(red: 0.45, green: 0.55, blue: 0.72))
                .offset(x: 6, y: -3)
        }
    }

    @ViewBuilder
    private func cell(day: Int, count: Int, today: Int, weekend: Bool,
                      mark: WorkCalendar.Mark?, size: CGFloat, font: CGFloat) -> some View {
        if day < 1 || day > count {
            Color.clear
        } else if day == today {
            // 今天红圈白字优先，休/班小字贴在红圈右上角外侧，不糊进圈里。
            Text("\(day)")
                .font(.system(size: font, weight: .semibold)).monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: size * 0.92, height: size * 0.92)
                .background(Circle().fill(Color.red))
                .overlay(alignment: .topTrailing) { markBadge(mark).offset(x: -2, y: -1) }
                .shadow(color: .clear, radius: 0)
        } else {
            // 放假日数字标红，补班日按工作日色（周末也不红），普通周末红字。
            Text("\(day)")
                .font(.system(size: font, weight: weight)).monospacedDigit()
                .foregroundStyle(mark == .rest || (weekend && mark != .work) ? Color.red : ink)
                .overlay(alignment: .topTrailing) { markBadge(mark) }
        }
    }
}

