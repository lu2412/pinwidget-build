// 倒计时小组件（v3.42 新增）：照用户「数天数」照片，左置顶大数字、右列其它事件。
// 数据存 App Group（Library.countdowns），主 App 倒计时页增删改；点按开主 App。
import SwiftUI
import WidgetKit

struct CountdownEntry: TimelineEntry {
    var date = Date.now
    var library = Library()
}

struct CountdownProvider: TimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry { CountdownEntry(library: Library.load()) }
    func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
        completion(CountdownEntry(library: Library.load()))
    }
    /// 今天加接下来两个午夜，天数靠午夜 entry 减一，之后 atEnd 续排。
    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
        let library = Library.load()
        let today = Calendar.current.startOfDay(for: .now)
        let entries = [CountdownEntry(library: library)] + (1...2).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: today)
        }.map { CountdownEntry(date: $0, library: library) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: CountdownEntry

    var body: some View {
        CountdownFaceView(events: entry.library.events,
                          look: entry.library.look,
                          date: entry.date,
                          big: family != .systemMedium,
                          flat: mode != .fullColor)
            .unredacted()
            .containerBackground(for: .widget) { Color.clear }
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "countdown", provider: CountdownProvider()) {
            CountdownWidgetView(entry: $0)
        }
        .configurationDisplayName("倒计时")
        .description("左边置顶的那个大数字，右边其它事件还有几天。")
        .supportedFamilies([.systemMedium, .systemLarge]) // v3.44 降部署 17 用普通机器编译，超大竖版是 iOS 27 独有尺寸、Xcode 26 SDK 无此符号，去掉
    }
}
