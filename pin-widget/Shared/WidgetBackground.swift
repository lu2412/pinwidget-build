// 小组件背景色（v3.45 新增）：主 App 外观里选，存 Library.background（#RRGGBB），
// nil=透明照现行透明玻璃；选了纯色日历+倒计时两个组件都吃这个色，
// 免得透明模糊在花壁纸上看不清。预览同步变。
import SwiftUI

extension Library {
    var backgroundColor: Color? { background.flatMap { Color(hex: $0) } }

    /// 背景色做成图片：桌面 Clear/Tinted 样式下系统走 accented 渲染，
    /// containerBackground 被换成玻璃、普通 Color 垫底被染白吃掉（v3.46 实证
    /// 预览变橙、桌面没变）；图片标 fullColor 才能在 accented 下保留原色。
    var backgroundImage: Image? {
        guard let color = backgroundColor else { return nil }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        let image = renderer.image { context in
            UIColor(color).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return Image(uiImage: image)
    }
}

extension View {
    /// accented（Clear/Tinted）下仍显示原色；iOS 17 无此 API 就原样。
    @ViewBuilder func fullColorInAccented() -> some View {
        if #available(iOS 18.0, *) {
            widgetAccentedRenderingMode(.fullColor)
        } else {
            self
        }
    }
}

extension Color {
    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt64(text, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X",
                      Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }
}
