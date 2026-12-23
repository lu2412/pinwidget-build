// 小组件包：日历 + 倒计时（v3.39 去掉启动器小组件，v3.42 加倒计时）。
import SwiftUI
import WidgetKit

@main
struct PlainWidgets: WidgetBundle {
    var body: some Widget {
        CalendarWidget()
        CountdownWidget()
    }
}
