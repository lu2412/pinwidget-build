// 小组件配置定义（v3.49 移到 Shared）：配置 Intent、倒计时实体/查询、
// 背景枚举、日历配置 Intent 必须主 App+扩展双 target 都编。v3.48 只定义在
// Widgets 扩展里，主 App 无 AppIntents 元数据，用户照片实证编辑界面存了
// 选择（左侧春节、右侧房租和春节、背景行只显「背景」二字）但 timeline
// 拿到默认空配置，桌面仍是提示文案。移 Shared 后两边元数据齐全。
import AppIntents
import Foundation
import WidgetKit

/// 长按编辑小组件里选的背景（v3.48）：配置自带，不经 App Group，
/// 重签丢 entitlement 也生效。透明是默认口径；配置没选时 provider
/// 用主 App 的 Library.background 兜底，选了透明则明确盖掉兜底。
/// 色值与主 App 外观里的色点一致。
enum WidgetBackgroundChoice: String, AppEnum {
    case transparent, white, black, blue, pink, purple, orange, green

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "背景"
    static var caseDisplayRepresentations: [WidgetBackgroundChoice: DisplayRepresentation] = [
        .transparent: "透明", .white: "白", .black: "黑", .blue: "蓝",
        .pink: "粉", .purple: "紫", .orange: "橙", .green: "绿",
    ]

    var hex: String? {
        switch self {
        case .transparent: return nil
        case .white: return "#FFFFFF"
        case .black: return "#000000"
        case .blue: return "#2F6FDE"
        case .pink: return "#F7A8B8"
        case .purple: return "#7C6BD9"
        case .orange: return "#F59E42"
        case .green: return "#3FA46A"
        }
    }
}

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

struct CalendarConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "日历"
    static var description = IntentDescription("左边日期、农历和节假日倒计时，右边整月日历。")

    @Parameter(title: "背景")
    var background: WidgetBackgroundChoice?

    init() {}
}

