// 倒计时小组件（v3.42 新增，v3.45 改可配置）：照用户「数天数」照片，
// 左置顶大数字、右列其它事件；长按→编辑小组件可选左侧（主）一个、
// 右侧列表最多 4 条，事件来自 App Group 里主 App 存的倒计时。
// 没配置时默认照旧（置顶左、其它右）。点按开主 App。
import AppIntents
import SwiftUI
import WidgetKit

/// 编辑小组件里可选的倒计时事件（读 App Group 的 library.events）。
struct CountdownEventEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "倒计时"
    static var defaultQuery = CountdownEventQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    init(event: CountdownEvent) {
        id = event.id.uuidString
        name = event.name
    }
}

struct CountdownEventQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CountdownEventEntity] {
        let events = Library.load().events
        return identifiers.compactMap { id in
            events.first { $0.id.uuidString == id }.map(CountdownEventEntity.init)
        }
    }

    func suggestedEntities() async throws -> [CountdownEventEntity] {
        Library.load().events.map(CountdownEventEntity.init)
    }

}

struct CountdownConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "倒计时"
    static var description = IntentDescription("左侧显示一个倒计时，右侧显示倒计时列表。")

    @Parameter(title: "左侧（主）")
    var main: CountdownEventEntity?

    @Parameter(title: "右侧（最多4条）")
    var list: [CountdownEventEntity]?

    init() {}
}

struct CountdownEntry: TimelineEntry {
    var date = Date.now
    var library = Library()
    var mainID: String?
    var mainName: String?
    var listIDs: [String]? // nil=从没配置过右侧，[]=配置过且右侧清空，两者不能混
    var listNames: [String]?

    /// 先按 id 找，找不到按名字兜底一次（旧版预置 id 每进程现生成、
    /// 存下的选择 id 已对不上时，靠名字把选的那条找回来，不静默变提示）。
    private func event(id: String, name: String?) -> CountdownEvent? {
        library.events.first { $0.id.uuidString == id }
            ?? name.flatMap { n in library.events.first { $0.name == n } }
    }

    /// 配置选的左侧事件；没选就是 nil，脸里显示提示，不默认塞。
    var mainEvent: CountdownEvent? {
        guard let mainID else { return nil }
        return event(id: mainID, name: mainName)
    }

    /// 配置选的右侧列表（按所选顺序、最多 4 条）；没选/清空就是空，不默认塞其它。
    var listEvents: [CountdownEvent] {
        Array((listIDs ?? []).enumerated().compactMap { index, id in
            event(id: id, name: listNames.flatMap { index < $0.count ? $0[index] : nil })
        }.prefix(4))
    }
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
        CountdownEntry(library: Library.load(),
                       mainID: configuration.main?.id,
                       mainName: configuration.main?.name,
                       listIDs: configuration.list?.map(\.id),
                       listNames: configuration.list?.map(\.name))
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
            if let bg = entry.library.backgroundImage { bg.resizable().fullColorInAccented().ignoresSafeArea() }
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
        .containerBackground(for: .widget) { entry.library.backgroundColor ?? Color.clear }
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
        .description("左边一个倒计时大数字，右边列表。长按编辑可选显示哪些。")
        .supportedFamilies([.systemMedium, .systemLarge]) // v3.44 降部署 17，超大竖版是 iOS 27 独有尺寸、Xcode 26 SDK 无此符号，去掉
    }
}
