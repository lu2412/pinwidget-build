// 小组件包：只留日历（v3.39 去掉启动器，v3.50 用户令删除倒计时组件，
// 从 WidgetBundle 注销，组件选择列表不再出现；倒计时代码保留不编入注册）。
import AppIntents
import SwiftUI
import WidgetKit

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
    }
}
