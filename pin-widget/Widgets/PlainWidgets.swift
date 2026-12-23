// 小组件包：日历 + 倒计时（v3.39 去掉启动器小组件，v3.42 加倒计时）。
import AppIntents
import SwiftUI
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

extension Image {
    /// accented（Clear/Tinted）下仍显示原色；iOS 17 无此 API 就原样。
    /// 只放扩展侧：widgetAccentedRenderingMode 在 WidgetKit 里，
    /// Shared 同时编进主 App，放那边没 import 会编译不过（v3.47 实证）。
    /// 该修饰符只在 Image 上、不在 View 上，扩展必须挂 Image（v3.47 编译实证）。
    @ViewBuilder func fullColorInAccented() -> some View {
        if #available(iOS 18.0, *) {
            self.widgetAccentedRenderingMode(.fullColor)
        } else {
            self
        }
    }
}

@main
struct PlainWidgets: WidgetBundle {
    var body: some Widget {
        CalendarWidget()
        CountdownWidget()
    }
}
