// 来源：sennnen/plain（MIT，见 LICENSE-plain.txt）的 Look/Library 存取骨架，
// v3.42 启动器去掉后只留外观与组件设置，新增倒计时事件。
import Foundation

struct Look: Codable, Hashable {
    enum Size: String, Codable, CaseIterable { case small, medium, large }
    enum Side: String, Codable, CaseIterable { case left, centre, right }
    enum Weight: String, Codable, CaseIterable { case light, regular, semibold }
    enum Ink: String, Codable, CaseIterable { case white, black }
    enum Face: String, Codable, CaseIterable { case plain, narrow, round, serif, mono }

    var size = Size.medium
    var side = Side.left          // 启动器遗留字段，留着兼容旧存档，不再用
    var weight = Weight.regular
    var ink = Ink.white
    var lowercase = true          // 同上
    var face = Face.plain

    init() {}

    /// Anything missing keeps its default, so an update never loses saved settings.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        size = (try? c.decode(Size.self, forKey: .size)) ?? size
        side = (try? c.decode(Side.self, forKey: .side)) ?? side
        weight = (try? c.decode(Weight.self, forKey: .weight)) ?? weight
        ink = (try? c.decode(Ink.self, forKey: .ink)) ?? ink
        lowercase = (try? c.decode(Bool.self, forKey: .lowercase)) ?? lowercase
        face = (try? c.decode(Face.self, forKey: .face)) ?? face
    }

    /// 外观「大小」对组件字号的缩放（中=定式原样）。
    var scale: CGFloat { [.small: 0.9, .medium: 1.0, .large: 1.08][size]! }
}

/// 倒计时事件：名字 + 日期，可置顶一个（组件左边大数字）。
struct CountdownEvent: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var date: Date
    var pinned = false

    /// 距今天数：正=还有，0=今天，负=已经过去。
    func days(from day: Date) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: day),
                                  to: cal.startOfDay(for: date)).day ?? 0
    }

    var dateText: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 2026).\(c.month ?? 1).\(c.day ?? 1)"
    }

    /// 照「数天数」照片：日期 · 剩余 / 已经 / 今天。
    func subText(from day: Date) -> String {
        let d = days(from: day)
        return dateText + " · " + (d > 0 ? "剩余" : d < 0 ? "已经" : "今天")
    }

    static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day)) ?? .now
    }

    /// 首次无数据时的预置三条（用户「数天数」照片里的）。
    /// id 必须写死：预置没落盘前每个进程各生成一份，id 现生成的话
    /// 编辑小组件里选的 id 与组件进程里的对不上，选了也不出现（v3.46 实证）。
    static let preset: [CountdownEvent] = [
        .init(id: UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000001")!,
              name: "杨雪的生日礼物🎂", date: day(2026, 12, 20), pinned: true),
        .init(id: UUID(uuidString: "A1B2C3D4-0002-4000-8000-000000000002")!,
              name: "2027年假期春节", date: day(2027, 1, 28)),
        .init(id: UUID(uuidString: "A1B2C3D4-0003-4000-8000-000000000003")!,
              name: "房租", date: day(2027, 2, 12)),
    ]
}

struct Library: Codable, Hashable {
    var look = Look()
    var showSeconds: Bool?   // nil=旧存档没这项，按开处理
    var showLunar: Bool?
    var showHoliday: Bool?
    var countdowns: [CountdownEvent]? // nil=还没存过，读时给预置；删空存 [] 不再回预置
    var background: String? // 旧存档兼容字段，v3.51 设置全删后不再读，背景固定透明

    var showsSeconds: Bool { showSeconds ?? true }
    var showsLunar: Bool { showLunar ?? true }
    var showsHoliday: Bool { showHoliday ?? true }

    var events: [CountdownEvent] {
        get { countdowns ?? CountdownEvent.preset }
        set { countdowns = newValue }
    }

    /// The shared container, set by PLAIN_GROUP in the build settings.
    static let group = Bundle.main.object(forInfoDictionaryKey: "PlainGroup") as? String ?? "group.com.donk.pinwidget"
    static let defaults = UserDefaults(suiteName: group) ?? .standard

    static func load() -> Library {
        var library: Library
        if let data = defaults.data(forKey: "library"),
           let saved = try? JSONDecoder().decode(Library.self, from: data) {
            library = saved
        } else {
            library = Library()
        }
        // 预置事件首次读到就落盘：countdowns 为 nil 时 events 只是临时给预置，
        // 不写回的话主 App/编辑/组件各进程看到的 id 可能对不上（v3.46 实证）。
        // 删空存的是 [] 不是 nil，不会把预置加回来。
        if library.countdowns == nil {
            library.countdowns = CountdownEvent.preset
            library.save()
        }
        return library
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { Self.defaults.set(data, forKey: "library") }
    }
}
