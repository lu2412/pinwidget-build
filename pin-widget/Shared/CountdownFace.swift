// 倒计时组件的脸（v3.42 新增）：照用户「数天数」照片——左边置顶事件名字+大数字+
// 日期·已经/剩余，右边列其它事件（名字、日期·剩余、右对齐天数），中间竖线。
// 组件与主 App 倒计时页预览共用。
import SwiftUI

struct CountdownFaceView: View {
    let events: [CountdownEvent]
    let look: Look
    var date = Date.now
    var big = false   // 中号 false，大号/超大号 true
    var flat = false
    var mainEvent: CountdownEvent? = nil  // 长按编辑选的左侧（主）
    var listEvents: [CountdownEvent]? = nil // 长按编辑选的右侧列表
    var usesSelection = false // 组件=true：选什么显示什么、没选不默认塞；主 App 预览=false 照旧置顶+其它

    private var ink: Color { look.ink == .white ? .white : .black }
    private var glow: Color {
        if flat { return .clear }
        return look.ink == .white ? .black.opacity(0.35) : .white.opacity(0.35)
    }
    private var weight: Font.Weight { [.light: .light, .regular: .regular, .semibold: .semibold][look.weight]! }
    private var design: Font.Design {
        [.plain: .default, .narrow: .default, .round: .rounded, .serif: .serif, .mono: .monospaced][look.face]!
    }
    private var pinned: CountdownEvent? {
        usesSelection ? mainEvent : (mainEvent ?? events.first { $0.pinned } ?? events.first)
    }
    private var others: [CountdownEvent] {
        if usesSelection { return Array((listEvents ?? []).filter { $0.id != pinned?.id }.prefix(4)) }
        if let listEvents { return Array(listEvents.filter { $0.id != pinned?.id }.prefix(4)) }
        return events.filter { $0.id != pinned?.id }
    }

    var body: some View {
        Group {
            if pinned != nil || !others.isEmpty {
                HStack(alignment: .center, spacing: 14) {
                    if let pinned {
                        main(pinned)
                    } else {
                        Text("长按编辑小组件\n选择倒计时")
                            .font(.system(size: 15, weight: weight))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if !others.isEmpty {
                        Divider().overlay(ink.opacity(0.4))
                        list
                    }
                }
            } else {
                Text(usesSelection ? "长按编辑小组件，选择倒计时" : "在快捷跳转里添加倒计时")
                    .font(.system(size: 15, weight: weight))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(ink)
        .fontDesign(design)
        .shadow(color: glow, radius: 1)
        .shadow(color: glow, radius: 7)
    }

    private func main(_ event: CountdownEvent) -> some View {
        VStack(spacing: big ? 10 : 6) {
            Text(event.name)
                .font(.system(size: (big ? 20 : 16) * look.scale, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.7)
            Text("\(abs(event.days(from: date)))")
                .font(.system(size: (big ? 64 : 48) * look.scale, weight: .bold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(event.subText(from: date))
                .font(.system(size: (big ? 15 : 13) * look.scale, weight: weight)).opacity(0.85)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: big ? 18 : (others.count > 3 ? 10 : 14)) {
            ForEach(Array(others.prefix(big ? 5 : 4))) { event in
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.name)
                            .font(.system(size: (big ? 17 : 15) * look.scale, weight: .medium))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(event.subText(from: date))
                            .font(.system(size: (big ? 13 : 12) * look.scale, weight: weight)).opacity(0.8)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("\(abs(event.days(from: date)))")
                        .font(.system(size: (big ? 24 : 20) * look.scale, weight: .semibold)).monospacedDigit()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
