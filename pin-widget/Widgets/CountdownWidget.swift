// 倒计时小组件（v3.42 新增，v3.45 改可配置）：照用户「数天数」照片，
// 左置顶大数字、右列其它事件；长按→编辑小组件可选左侧（主）一个、
// 右侧列表最多 4 条、背景色。没选不默认塞，右边清空真空。点按开主 App。
//
// v3.48 自带配置：重签后 App Group entitlement 可能被去掉，主 App 与扩展
// 读不到同一份 library（v3.47 真机：选了无显示、背景色无变化）。实体 id
// 直接编码名字+日期+置顶，entities(for:) 仅凭 id 还原，timeline 仅凭配置
// 里的实体画，不再查 library.events。suggestedEntities 仍列 library 事件
// 供选（读不到时至少有预置三条）。背景色也进组件配置，主 App 设置只作兜底。
import AppIntents
import SwiftUI
import WidgetKit

struct CountdownEntry: TimelineEntry {
    var date = Date.now
    var library = Library()
    var mainEvent: CountdownEvent? // 没选就是 nil，脸里显示提示，不默认塞
    var listEvents: [CountdownEvent] = [] // 没选/清空就是空，不默认塞其它
    var backgroundHex: String? // 已解析的最终背景，nil=透明
}

struct CountdownProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry {
        CountdownEntry(library: Library.load())
    }

    func snapshot(for configuration: CountdownConfigIntent, in context: Context) async -> CountdownEntry {
        entry(for: configuration)
    }

    /// 今天加接下来两个午夜，天数靠午夜 entry 减一，之后 atEnd 续排。
    func timeline(for configuration: CountdownConfigIntent, in context: Context) async -> Timeline<CountdownEntry> {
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

    private func entry(for configuration: CountdownConfigIntent) -> CountdownEntry {
        let library = Library.load()
        // 配置选了背景（包括透明）就用配置的，没选才用主 App 设置兜底。
        let hex: String?
        if let choice = configuration.background {
            hex = choice.hex
        } else {
            hex = library.background
        }
        // 自定义名字+日期都填了优先显示自定义，清空名字恢复左侧选择。
        var mainEvent = configuration.main?.event
        if let name = configuration.customName?.trimmingCharacters(in: .whitespaces),
           !name.isEmpty, let date = configuration.customDate {
            mainEvent = CountdownEventEntity(
                event: CountdownEvent(name: name, date: date, pinned: true)).event
        }
        return CountdownEntry(
            library: library,
            mainEvent: mainEvent,
            listEvents: Array((configuration.list ?? []).map(\.event).prefix(4)),
            backgroundHex: hex)
    }
}

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: CountdownEntry

    var body: some View {
        ZStack {
            // 选了纯色就在脸底铺满色块：透明 descriptor 下 containerBackground
            // 会被系统玻璃盖掉，光靠它变不了色（v3.45 真机实证）。
            if let bg = solidBackgroundImage(hex: entry.backgroundHex) {
                bg.resizable().fullColorInAccented().ignoresSafeArea()
            }
            CountdownFaceView(events: entry.library.events,
                              look: entry.library.look,
                              date: entry.date,
                              big: family != .systemMedium,
                              flat: mode != .fullColor,
                              mainEvent: entry.mainEvent,
                              listEvents: entry.listEvents,
                              usesSelection: true)
        }
        .unredacted()
        .containerBackground(for: .widget) {
            entry.backgroundHex.flatMap { Color(hex: $0) } ?? Color.clear
        }
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "countdown",
                               intent: CountdownConfigIntent.self,
                               provider: CountdownProvider()) {
            CountdownWidgetView(entry: $0)
        }
        .configurationDisplayName("倒计时")
        .description("左边一个倒计时大数字，右边列表。长按编辑可选显示哪些和背景色。")
        .supportedFamilies([.systemMedium, .systemLarge]) // v3.44 降部署 17，超大竖版是 iOS 27 独有尺寸、Xcode 26 SDK 无此符号，去掉
    }
}
