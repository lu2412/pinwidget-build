// 小组件背景色（v3.45 新增）：主 App 外观里选，存 Library.background（#RRGGBB），
// nil=透明照现行透明玻璃；选了纯色日历+倒计时两个组件都吃这个色，
// 免得透明模糊在花壁纸上看不清。预览同步变。
import SwiftUI

extension Library {
    var backgroundColor: Color? { background.flatMap { Color(hex: $0) } }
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
