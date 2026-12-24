// 日历小组件（v3.38 新增，v3.41 方案一布局，脸在 Shared/CalendarFace.swift
// 供主 App 预览复用）。v3.51 设置全删：恢复静态组件、固定默认样子
// （秒数/农历/节假日全开、默认字体字色）与透明背景，旧存档里的
// 背景色/开关/外观值一律不再读、不再影响渲染。kind 仍为 calendar，
// 桌面已放组件不受影响。透明背景：Transparent.m 对整个扩展生效。
import SwiftUI
import WidgetKit

struct CalendarEntry: TimelineEntry {
    var date = Date.now
}

struct CalendarProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarEntry {
        CalendarEntry()
    }

    func getSnapshot(in context: Context, completion: @escaping (CalendarEntry) -> Void) {
        completion(CalendarEntry())
    }

    /// 今天加接下来两个午夜，换日/换月/倒计时减一都靠午夜 entry，之后 atEnd 续排。
    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarEntry>) -> Void) {
        let today = Calendar.current.startOfDay(for: .now)
        let entries = [CalendarEntry()] + (1...2).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: today)
        }.map { CalendarEntry(date: $0) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct CalendarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: CalendarEntry

    var body: some View {
        CalendarFaceView(look: Look(),
                         showSeconds: true,
                         showLunar: true,
                         showHoliday: true,
                         date: entry.date,
                         big: family != .systemMedium,
                         flat: mode != .fullColor)
            .unredacted()
            .containerBackground(for: .widget) { Color.clear }
            .widgetURL(URL(string: "calshow://")) // 点按开系统日历
    }
}

struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "calendar", provider: CalendarProvider()) {
            CalendarWidgetView(entry: $0)
        }
        .configurationDisplayName("日历")
        .description("左边日期、农历和节假日倒计时，右边整月日历。")
        .supportedFamilies([.systemMedium, .systemLarge]) // v3.44 降部署 17 用普通机器编译，超大竖版是 iOS 27 独有尺寸、Xcode 26 SDK 无此符号，去掉
    }
}
