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

/// 编辑小组件里可选的倒计时事件，数据全在 id 里，不依赖 App Group。
struct CountdownEventEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "倒计时"
    static var defaultQuery = CountdownEventQuery()

    var id: String
    var name: String
    var date: Date
    var pinned: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    init(event: CountdownEvent) {
        name = event.name
        date = event.date
        pinned = event.pinned
        id = Self.encode(name: event.name, date: event.date, pinned: event.pinned)
    }

    private init(id: String, name: String, date: Date, pinned: Bool) {
        self.id = id
        self.name = name
        self.date = date
        self.pinned = pinned
    }

    /// id 格式 v1|置顶(0/1)|yyyy-MM-dd|名字(base64)，名字含任意字符都不串。
    static func encode(name: String, date: Date, pinned: Bool) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
        let encoded = Data(name.utf8).base64EncodedString()
        return "v1|\(pinned ? 1 : 0)|\(day)|\(encoded)"
    }

    /// 仅凭 id 还原实体；旧版 UUID id 在预置/library 里找得到也还原，
    /// 找不到返回 nil（系统会把失效选择清掉，用户重选一次即可）。
    init?(identifier: String) {
        let parts = identifier.split(separator: "|", maxSplits: 3).map(String.init)
        if parts.count == 4, parts[0] == "v1",
           let nameData = Data(base64Encoded: parts[3]),
           let name = String(data: nameData, encoding: .utf8) {
            let day = parts[2].split(separator: "-").compactMap { Int($0) }
            guard day.count == 3 else { return nil }
            self.init(id: identifier, name: name,
                      date: CountdownEvent.day(day[0], day[1], day[2]),
                      pinned: parts[1] == "1")
            return
        }
        // 旧版选择存的是事件 UUID：预置写死 id 先对，library 读得到再对。
        let known = CountdownEvent.preset + Library.load().events
        guard let event = known.first(where: { $0.id.uuidString == identifier }) else { return nil }
        self.init(id: identifier, name: event.name, date: event.date, pinned: event.pinned)
    }

    /// 还原成脸要的事件。id 按名字+日期确定性生成，同一事件在左/右
    /// 两处构造出来 id 相同，脸里去重才生效。
    var event: CountdownEvent {
        CountdownEvent(id: Self.stableID(name: name, date: date),
                       name: name, date: date, pinned: pinned)
    }

    private static func stableID(name: String, date: Date) -> UUID {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in "\(name)|\(date.timeIntervalSince1970)".utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x100000001b3
        }
        let hex = String(format: "%016llx%016llx", hash, hash ^ 0x9e3779b97f4a7c15)
        let uuid = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-4\(hex.dropFirst(13).prefix(3))-8\(hex.dropFirst(17).prefix(3))-\(hex.suffix(12))"
        return UUID(uuidString: uuid) ?? UUID()
    }
}

struct CountdownEventQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CountdownEventEntity] {
        identifiers.compactMap(CountdownEventEntity.init(identifier:))
    }

    func suggestedEntities() async throws -> [CountdownEventEntity] {
        Library.load().events.map(CountdownEventEntity.init)
    }
}

struct CountdownConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "倒计时"
    static var description = IntentDescription("左侧显示一个倒计时，右侧显示倒计时列表。软件里新增的选不到时，填自定义名字和日期。")

    @Parameter(title: "左侧（主）")
    var main: CountdownEventEntity?

    @Parameter(title: "右侧（最多4条）")
    var list: [CountdownEventEntity]?

    // 自定义兜底（v3.48）：主 App 与扩展共享数据不通时，软件里新增的事件
    // 不会出现在上面的选择列表。名字+日期都填了就显示在左边（盖过左侧选择），
    // 清空自定义名字恢复用左侧选择。全程不经 App Group。
    @Parameter(title: "自定义名字")
    var customName: String?

    @Parameter(title: "自定义日期")
    var customDate: Date?

    @Parameter(title: "背景")
    var background: WidgetBackgroundChoice?

    init() {}
}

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
