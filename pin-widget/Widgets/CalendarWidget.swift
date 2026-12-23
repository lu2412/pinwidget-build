// 日历小组件（v3.38 新增，v3.41 方案一布局，v3.42 脸抽到 Shared/CalendarFace.swift
// 供主 App 预览复用，并接秒数/农历/节假日倒计时三个显示开关）。
// v3.48 改可配置：长按编辑可选背景色，不依赖 App Group 传主 App 设置
// （重签后 entitlement 可能被去掉，v3.47 真机背景色无变化）；
// 配置没选时仍用主 App 设置兜底。透明背景：Transparent.m 对整个扩展生效。
import AppIntents
import SwiftUI
import WidgetKit

struct CalendarConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "日历"
    static var description = IntentDescription("左边日期、农历和节假日倒计时，右边整月日历。")

    @Parameter(title: "背景")
    var background: WidgetBackgroundChoice?

    init() {}
}

struct CalendarEntry: TimelineEntry {
    var date = Date.now
    var library = Library()
    var backgroundHex: String? // 已解析的最终背景，nil=透明
}

struct CalendarProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CalendarEntry {
        let library = Library.load()
        return CalendarEntry(library: library, backgroundHex: library.background)
    }

    func snapshot(for configuration: CalendarConfigIntent, in context: Context) async -> CalendarEntry {
        entry(for: configuration)
    }

    /// 今天加接下来两个午夜，换日/换月/倒计时减一都靠午夜 entry，之后 atEnd 续排。
    func timeline(for configuration: CalendarConfigIntent, in context: Context) async -> Timeline<CalendarEntry> {
        let first = entry(for: configuration)
        let today = Calendar.current.startOfDay(for: .now)
        let entries = [first] + (1...2).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: today)
        }.map { date in
            var next = first
            next.date = date
            return next
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for configuration: CalendarConfigIntent) -> CalendarEntry {
        let library = Library.load()
        // 配置选了背景（包括透明）就用配置的，没选才用主 App 设置兜底。
        let hex: String?
        if let choice = configuration.background {
            hex = choice.hex
        } else {
            hex = library.background
        }
        return CalendarEntry(library: library, backgroundHex: hex)
    }
}

struct CalendarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: CalendarEntry

    var body: some View {
        ZStack {
            if let bg = solidBackgroundImage(hex: entry.backgroundHex) {
                bg.resizable().fullColorInAccented().ignoresSafeArea()
            }
            CalendarFaceView(look: entry.library.look,
                             showSeconds: entry.library.showsSeconds,
                             showLunar: entry.library.showsLunar,
                             showHoliday: entry.library.showsHoliday,
                             date: entry.date,
                             big: family != .systemMedium,
                             flat: mode != .fullColor)
        }
        .unredacted()
        .containerBackground(for: .widget) {
            entry.backgroundHex.flatMap { Color(hex: $0) } ?? Color.clear
        }
        .widgetURL(URL(string: "calshow://")) // 点按开系统日历
    }
}

struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "calendar",
                               intent: CalendarConfigIntent.self,
                               provider: CalendarProvider()) {
            CalendarWidgetView(entry: $0)
        }
        .configurationDisplayName("日历")
        .description("左边日期、农历和节假日倒计时，右边整月日历。长按编辑可选背景色。")
        .supportedFamilies([.systemMedium, .systemLarge]) // v3.44 降部署 17 用普通机器编译，超大竖版是 iOS 27 独有尺寸、Xcode 26 SDK 无此符号，去掉
    }
}
