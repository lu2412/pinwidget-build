// 主 App 页面（v3.55：上滑清空；实时结果大字显示、算式运算符绿色、历史记录、长按退格清空、点结果复制，照其照片样式；
// 小组件功能不动，仍是日历组件固定默认样子、透明背景）。
import SwiftUI
import UIKit

struct EditorView: View {
    @State private var expression = ""
    @State private var justEvaluated = false
    @State private var history: [String] = UserDefaults.standard.stringArray(forKey: "calcHistory") ?? []
    @State private var showHistory = false
    @State private var copied = false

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
                part.foregroundColor = Color(red: 0.20, green: 0.78, blue: 0.35)
            }
            result += part
        }
        return result
    }

    private let rows: [[Key]] = [
        [.text("("), .text(")"), .text("%"), .op("/")],
        [.text("7"), .text("8"), .text("9"), .op("×")],
        [.text("4"), .text("5"), .text("6"), .op("-")],
        [.text("1"), .text("2"), .text("3"), .op("+")],
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("版本 3.55")
                    .font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button {
                    showHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 22))
                        .foregroundStyle(Color(red: 0.20, green: 0.78, blue: 0.35))
                }
                .accessibilityLabel("历史记录")
            }
            .padding(.horizontal, 24).padding(.top, 8)

            Spacer()

            VStack(alignment: .trailing, spacing: 10) {
                if let liveResult {
                    Button {
                        UIPasteboard.general.string = liveResult
                        copied = true
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("=")
                                .font(.system(size: 40))
                                .foregroundStyle(.secondary)
                            Text(liveResult)
                                .font(.system(size: 72, weight: .regular))
                                .lineLimit(1)
                                .minimumScaleFactor(0.35)
                                .foregroundStyle(.primary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("结果 \(liveResult)，点按复制")
                    Divider()
                }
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
                    Button {
                        backspace()
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.system(size: 26))
                            .foregroundStyle(.primary)
                            .frame(width: 52, height: 52)
                    }
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                        expression = ""
                        justEvaluated = false
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    })
                    .accessibilityLabel("删除，长按清空")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)

            GeometryReader { geo in
                let unit = (geo.size.width - 42) / 4
                VStack(spacing: 14) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 14) {
                            ForEach(row, id: \.label) { key in
                                keyButton(key, width: unit)
                            }
                        }
                    }
                    HStack(spacing: 14) {
                        keyButton(.text("0"), width: unit * 2 + 14)
                        keyButton(.text("."), width: unit)
                        keyButton(.equals, width: unit)
                    }
                }
            }
            .frame(height: 82 * 5 + 14 * 4)
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color(.systemBackground))
        .simultaneousGesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    if value.translation.height < -60,
                       abs(value.translation.height) > abs(value.translation.width) {
                        expression = ""
                        justEvaluated = false
                        copied = false
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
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

    private func keyButton(_ key: Key, width: CGFloat) -> some View {
        Button {
            tap(key)
        } label: {
            Text(key.label)
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(key.foreground)
                .frame(width: width, height: 82)
                .background(key.background, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tap(_ key: Key) {
        copied = false
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
            append(symbol)
        case .text(let symbol):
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
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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

    var background: Color {
        switch self {
        case .text: return Color(.systemGray5)
        case .op: return Color(red: 0.20, green: 0.78, blue: 0.35)
        case .equals: return Color(red: 1.0, green: 0.23, blue: 0.19)
        }
    }

    var foreground: Color {
        switch self {
        case .text: return .primary
        case .op, .equals: return .white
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
