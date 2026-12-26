// 主 App 页面（v3.61：直接出结果＋长按复制计算过程；按钮正圆细边微影＋纸带方键风格（方键、纸带历史、AC/±）；上滑清空、多主题；实时结果大字显示、算式运算符绿色、历史记录、长按退格清空、点结果复制，照其照片样式；
// 小组件功能不动，仍是日历组件固定默认样子、透明背景）。
import SwiftUI
import UIKit
import AudioToolbox

struct EditorView: View {
    @State private var expression = ""
    @State private var justEvaluated = false
    @State private var history: [String] = UserDefaults.standard.stringArray(forKey: "calcHistory") ?? []
    @State private var showHistory = false
    @State private var copied = false
    @State private var showThemes = false
    @State private var showSettings = false
    @AppStorage("calcSound") private var soundOn = true
    @AppStorage("calcVibration") private var vibrationOn = true

    private func feedback(medium: Bool = false) {
        if vibrationOn {
            UIImpactFeedbackGenerator(style: medium ? .medium : .light).impactOccurred()
        }
        if soundOn {
            AudioServicesPlaySystemSound(1104)
        }
    }
    @AppStorage("calcTheme") private var themeIndex = 0

    private var theme: CalcTheme { CalcTheme.all[min(max(themeIndex, 0), CalcTheme.all.count - 1)] }

    private var liveResult: String? {
        var text = expression
        while let last = text.last, "+-×/(".contains(last) { text.removeLast() }
        let open = text.filter { $0 == "(" }.count
        let close = text.filter { $0 == ")" }.count
        if open > close { text += String(repeating: ")", count: open - close) }
        guard !text.isEmpty, let value = Calculator.evaluate(text) else { return nil }
        return Calculator.format(value)
    }

    private var coloredExpression: AttributedString {
        var result = AttributedString()
        for char in expression {
            var part = AttributedString(String(char))
            if "+-×/%()".contains(char) {
                part.foregroundColor = theme.accent
            }
            result += part
        }
        return result
    }

    private var rows: [[Key]] {
        if theme.square {
            return [
                [.text("AC"), .text("+/-"), .text("%"), .op("÷")],
                [.text("7"), .text("8"), .text("9"), .op("×")],
                [.text("4"), .text("5"), .text("6"), .op("-")],
                [.text("1"), .text("2"), .text("3"), .op("+")],
            ]
        }
        return [
            [.text("("), .text(")"), .text("%"), .op("/")],
            [.text("7"), .text("8"), .text("9"), .op("×")],
            [.text("4"), .text("5"), .text("6"), .op("-")],
            [.text("1"), .text("2"), .text("3"), .op("+")],
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("版本 3.61")
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 22))
                        .foregroundStyle(theme.accent)
                }
                .accessibilityLabel("设置")
                Button {
                    showThemes = true
                } label: {
                    Image(systemName: "paintpalette")
                        .font(.system(size: 22))
                        .foregroundStyle(theme.accent)
                }
                .accessibilityLabel("主题")
                Button {
                    showHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 22))
                        .foregroundStyle(theme.accent)
                }
                .accessibilityLabel("历史记录")
            }
            .padding(.horizontal, 24).padding(.top, 8)

            Spacer()

            VStack(alignment: .trailing, spacing: 10) {
                if theme.square {
                    ForEach(Array(history.prefix(3).reversed()), id: \.self) { item in
                        let parts = item.components(separatedBy: " = ")
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(parts.first ?? item)
                                .font(.system(size: 15)).foregroundStyle(.secondary)
                            Text("= " + (parts.last ?? ""))
                                .font(.system(size: 22, weight: .semibold)).foregroundStyle(theme.text)
                        }
                    }
                    Text(expression.isEmpty ? "0" : coloredExpression)
                        .font(.system(size: 44, weight: .regular))
                        .lineLimit(2).minimumScaleFactor(0.4)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(theme.text)
                        .padding(.top, 18)
                    if let liveResult, !expression.isEmpty {
                        Text("= " + liveResult)
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(theme.text)
                    }
                } else if let liveResult {
                    Button {
                        UIPasteboard.general.string = liveResult
                        copied = true
                        feedback()
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("=")
                                .font(.system(size: 40))
                                .foregroundStyle(.secondary)
                            Text(liveResult)
                                .font(.system(size: 72, weight: .regular))
                                .lineLimit(1)
                                .minimumScaleFactor(0.35)
                                .foregroundStyle(theme.text)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("结果 \(liveResult)，点按复制")
                    Divider()
                }
                if !theme.square {
                HStack(alignment: .center) {
                    Spacer()
                    if copied {
                        Text("已复制").font(.footnote).foregroundStyle(.secondary)
                    }
                    Text(expression.isEmpty ? AttributedString(" ") : coloredExpression)
                        .font(.system(size: 36, weight: .regular))
                        .lineLimit(2)
                        .minimumScaleFactor(0.4)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(theme.text)
                    Button {
                        backspace()
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.system(size: 26))
                            .foregroundStyle(theme.text)
                            .frame(width: 52, height: 52)
                    }
                    .sheet(isPresented: $showSettings) {
            NavigationStack {
                List {
                    Toggle("点击音效", isOn: $soundOn)
                    Toggle("震动", isOn: $vibrationOn)
                }
                .navigationTitle("设置")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showThemes) {
            NavigationStack {
                List {
                    ForEach(Array(CalcTheme.all.enumerated()), id: \.offset) { index, item in
                        Button {
                            themeIndex = index
                            showThemes = false
                        } label: {
                            HStack(spacing: 12) {
                                Circle().fill(item.accent).frame(width: 26, height: 26)
                                Circle().fill(item.equals).frame(width: 26, height: 26)
                                Text(item.name).foregroundStyle(.primary)
                                Spacer()
                                if index == themeIndex {
                                    Image(systemName: "checkmark").foregroundStyle(item.accent)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("主题")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                        expression = ""
                        justEvaluated = false
                        feedback(medium: true)
                    })
                    .accessibilityLabel("删除，长按清空")
                }
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
            .contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: 0.5) {
                if let liveResult, !expression.isEmpty {
                    UIPasteboard.general.string = "\(expression) = \(liveResult)"
                    copied = true
                    feedback(medium: true)
                }
            }

            GeometryReader { geo in
                let unit = theme.square ? (geo.size.width - 30) / 4 : (geo.size.width - 54) / 4
                VStack(spacing: theme.square ? 10 : 18) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: theme.square ? 10 : 18) {
                            ForEach(row, id: \.label) { key in
                                keyButton(key, width: unit, diameter: unit)
                            }
                        }
                    }
                    HStack(spacing: theme.square ? 10 : 18) {
                        if theme.square {
                            keyButton(.text("0"), width: unit, diameter: unit)
                            keyButton(.text("."), width: unit, diameter: unit)
                            keyButton(.text("⌫"), width: unit, diameter: unit)
                            keyButton(.equals, width: unit, diameter: unit)
                        } else {
                            keyButton(.text("0"), width: unit * 2 + 18, diameter: unit, leadingZero: true)
                            keyButton(.text("."), width: unit, diameter: unit)
                            keyButton(.equals, width: unit, diameter: unit)
                        }
                    }
                }
            }
            .frame(height: theme.square ? 68 * 5 + 10 * 4 : ((UIScreen.main.bounds.width - 48 - 54) / 4) * 5 + 18 * 4)
            .padding(.horizontal, theme.square ? 16 : 24)
            .padding(.bottom, 28)
        }
        .background(theme.background)
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                List {
                    Toggle("点击音效", isOn: $soundOn)
                    Toggle("震动", isOn: $vibrationOn)
                }
                .navigationTitle("设置")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showThemes) {
            NavigationStack {
                List {
                    ForEach(Array(CalcTheme.all.enumerated()), id: \.offset) { index, item in
                        Button {
                            themeIndex = index
                            showThemes = false
                        } label: {
                            HStack(spacing: 12) {
                                Circle().fill(item.accent).frame(width: 26, height: 26)
                                Circle().fill(item.equals).frame(width: 26, height: 26)
                                Text(item.name).foregroundStyle(.primary)
                                Spacer()
                                if index == themeIndex {
                                    Image(systemName: "checkmark").foregroundStyle(item.accent)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("主题")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    if value.translation.height < -60,
                       abs(value.translation.height) > abs(value.translation.width) {
                        expression = ""
                        justEvaluated = false
                        copied = false
                        feedback(medium: true)
                    }
                }
        )
        .sheet(isPresented: $showHistory) {
            NavigationStack {
                List {
                    if history.isEmpty {
                        Text("暂无记录").foregroundStyle(.secondary)
                    }
                    ForEach(history, id: \.self) { item in
                        Button(item) {
                            expression = item.components(separatedBy: " = ").first ?? item
                            justEvaluated = false
                            showHistory = false
                        }
                        .foregroundStyle(.primary)
                    }
                }
                .navigationTitle("历史记录")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("清空") {
                            history = []
                            UserDefaults.standard.removeObject(forKey: "calcHistory")
                        }
                    }
                }
            }
        }
    }

    private func keyButton(_ key: Key, width: CGFloat, diameter: CGFloat, leadingZero: Bool = false) -> some View {
        Button {
            tap(key)
        } label: {
            Text(key.label)
                .font(.system(size: theme.square ? 24 : 32, weight: .regular))
                .foregroundStyle(keyForeground(key))
                .frame(width: width, height: theme.square ? 68 : diameter,
                       alignment: leadingZero ? .leading : .center)
                .offset(x: leadingZero ? 30 : 0)
                .background(keyBackground(key), in: keyShape)
                .overlay(keyShape.stroke(Color.primary.opacity(theme.square ? 0 : 0.08), lineWidth: 0.5))
                .shadow(color: .black.opacity(theme.square ? 0 : 0.08), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }

    private var keyShape: AnyShape {
        theme.square ? AnyShape(RoundedRectangle(cornerRadius: 14)) : AnyShape(Capsule())
    }

    private func keyBackground(_ key: Key) -> Color {
        switch key {
        case .text: return theme.keyBackground
        case .op: return theme.square ? theme.keyBackground : theme.accent
        case .equals: return theme.equals
        }
    }

    private func keyForeground(_ key: Key) -> Color {
        switch key {
        case .text: return theme.keyText
        case .op: return theme.square ? theme.accent : .white
        case .equals: return .white
        }
    }

    private func tap(_ key: Key) {
        copied = false
        feedback()
        switch key {
        case .equals:
            if let value = Calculator.evaluate(expression) {
                let result = Calculator.format(value)
                if expression != result {
                    history.insert("\(expression) = \(result)", at: 0)
                    history = Array(history.prefix(50))
                    UserDefaults.standard.set(history, forKey: "calcHistory")
                }
                expression = result
                justEvaluated = true
            }
        case .op(let symbol):
            justEvaluated = false
            append(symbol == "÷" ? "/" : symbol)
        case .text(let symbol):
            if symbol == "AC" {
                expression = ""
                justEvaluated = false
                return
            }
            if symbol == "⌫" {
                backspace()
                return
            }
            if symbol == "+/-" {
                if !expression.isEmpty {
                    expression = expression.hasPrefix("-(") && expression.hasSuffix(")")
                        ? String(expression.dropFirst(2).dropLast())
                        : "-(" + expression + ")"
                }
                justEvaluated = false
                return
            }
            if justEvaluated, symbol.first?.isNumber == true || symbol == "." || symbol == "(" {
                expression = ""
            }
            justEvaluated = false
            append(symbol)
        }
    }

    private func append(_ symbol: String) {
        if expression.count < 60 { expression += symbol }
    }

    private func backspace() {
        feedback()
        if !expression.isEmpty { expression.removeLast() }
        justEvaluated = false
    }
}

private enum Key: Hashable {
    case text(String)
    case op(String)
    case equals

    var label: String {
        switch self {
        case .text(let s), .op(let s): return s
        case .equals: return "="
        }
    }

}

/// 表达式求值：+ - × /、括号、百分号（后缀，50% = 0.5）、一元负号。
private enum Calculator {
    static func evaluate(_ source: String) -> Double? {
        var parser = Parser(chars: Array(source))
        guard let value = parser.parseExpression(), parser.atEnd, value.isFinite else { return nil }
        return value
    }

    static func format(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 1e15 {
            return String(Int64(value))
        }
        var text = String(format: "%.10f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    private struct Parser {
        let chars: [Character]
        var index = 0

        var atEnd: Bool { index >= chars.count }

        mutating func parseExpression() -> Double? {
            guard var value = parseTerm() else { return nil }
            while let c = peek(), c == "+" || c == "-" {
                index += 1
                guard let rhs = parseTerm() else { return nil }
                value = c == "+" ? value + rhs : value - rhs
            }
            return value
        }

        mutating func parseTerm() -> Double? {
            guard var value = parseFactor() else { return nil }
            while let c = peek(), c == "×" || c == "/" || c == "*" {
                index += 1
                guard let rhs = parseFactor() else { return nil }
                if c == "/" {
                    if rhs == 0 { return nil }
                    value /= rhs
                } else {
                    value *= rhs
                }
            }
            return value
        }

        mutating func parseFactor() -> Double? {
            if peek() == "-" {
                index += 1
                guard let value = parseFactor() else { return nil }
                return -value
            }
            if peek() == "+" {
                index += 1
                return parseFactor()
            }
            guard var value = parseAtom() else { return nil }
            while peek() == "%" {
                index += 1
                value /= 100
            }
            return value
        }

        mutating func parseAtom() -> Double? {
            if peek() == "(" {
                index += 1
                guard let value = parseExpression(), peek() == ")" else { return nil }
                index += 1
                return value
            }
            var text = ""
            var dots = 0
            while let c = peek(), c.isNumber || c == "." {
                if c == "." { dots += 1 }
                text.append(c)
                index += 1
            }
            guard dots <= 1, !text.isEmpty, text != "." else { return nil }
            return Double(text)
        }

        func peek() -> Character? {
            index < chars.count ? chars[index] : nil
        }
    }
}

private struct CalcTheme {
    let name: String
    let accent: Color
    let equals: Color
    let background: Color
    let keyBackground: Color
    let keyText: Color
    let text: Color
    var square: Bool = false

    static let all: [CalcTheme] = [
        CalcTheme(name: "经典绿红", accent: Color(red: 0.20, green: 0.78, blue: 0.35),
                  equals: Color(red: 1.0, green: 0.23, blue: 0.19),
                  background: Color(.systemBackground), keyBackground: Color(.systemGray5),
                  keyText: .primary, text: .primary),
        CalcTheme(name: "天空蓝", accent: Color(red: 0.0, green: 0.48, blue: 1.0),
                  equals: Color(red: 0.35, green: 0.34, blue: 0.84),
                  background: Color(.systemBackground), keyBackground: Color(.systemGray5),
                  keyText: .primary, text: .primary),
        CalcTheme(name: "葡萄紫", accent: Color(red: 0.69, green: 0.32, blue: 0.87),
                  equals: Color(red: 1.0, green: 0.18, blue: 0.33),
                  background: Color(.systemBackground), keyBackground: Color(.systemGray5),
                  keyText: .primary, text: .primary),
        CalcTheme(name: "活力橙", accent: Color(red: 1.0, green: 0.58, blue: 0.0),
                  equals: Color(red: 1.0, green: 0.23, blue: 0.19),
                  background: Color(.systemBackground), keyBackground: Color(.systemGray5),
                  keyText: .primary, text: .primary),
        CalcTheme(name: "樱花粉", accent: Color(red: 1.0, green: 0.41, blue: 0.71),
                  equals: Color(red: 0.69, green: 0.32, blue: 0.87),
                  background: Color(.systemBackground), keyBackground: Color(.systemGray5),
                  keyText: .primary, text: .primary),
        CalcTheme(name: "深色", accent: Color(red: 0.20, green: 0.78, blue: 0.35),
                  equals: Color(red: 1.0, green: 0.23, blue: 0.19),
                  background: .black, keyBackground: Color(white: 0.16),
                  keyText: .white, text: .white),
        CalcTheme(name: "纸带方键", accent: Color(red: 0.35, green: 0.66, blue: 0.84),
                  equals: Color(red: 0.35, green: 0.66, blue: 0.84),
                  background: Color(red: 0.96, green: 0.94, blue: 0.98),
                  keyBackground: Color(red: 0.93, green: 0.90, blue: 0.96),
                  keyText: .primary, text: .primary, square: true),
        CalcTheme(name: "深蓝夜", accent: Color(red: 0.25, green: 0.62, blue: 1.0),
                  equals: Color(red: 1.0, green: 0.42, blue: 0.42),
                  background: Color(red: 0.04, green: 0.07, blue: 0.16),
                  keyBackground: Color(red: 0.11, green: 0.16, blue: 0.30),
                  keyText: .white, text: .white),
    ]
}
