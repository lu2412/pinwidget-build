// 主 App 设置页（v3.42 清理：启动器旧界面全删，只剩组件相关——
// 顶部日历组件实时预览、显示开关、倒计时入口、外观）。
import SwiftUI

struct EditorView: View {
    @Binding var library: Library

    var body: some View {
        NavigationStack {
            List {
                Section { Preview(library: library) }
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)

                Section("显示") {
                    Toggle("秒数", isOn: flag(\.showSeconds))
                    Toggle("农历", isOn: flag(\.showLunar))
                    Toggle("节假日倒计时", isOn: flag(\.showHoliday))
                }

                Section {
                    NavigationLink {
                        CountdownView(library: $library)
                    } label: {
                        LabeledContent("倒计时", value: "\(library.events.count) 个")
                    }
                }

                Section("外观") {
                    choice("大小", $library.look.size)
                    choice("粗细", $library.look.weight)
                    Picker("字体", selection: $library.look.face) {
                        ForEach(Look.Face.allCases, id: \.self) { Text(Self.label($0.rawValue)).tag($0) }
                    }
                    choice("文字颜色", $library.look.ink)
                }

                Section {
                    Text("版本 3.44")
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("快捷跳转")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    /// 显示开关：存档里 nil 按开，拨动后写实值，组件读同一份 Library。
    private func flag(_ key: WritableKeyPath<Library, Bool?>) -> Binding<Bool> {
        .init(get: { library[keyPath: key] ?? true },
              set: { library[keyPath: key] = $0 })
    }

    private static func label(_ raw: String) -> String {
        ["small": "小", "medium": "中", "large": "大",
         "light": "细", "regular": "常规", "semibold": "半粗", "white": "白", "black": "黑",
         "plain": "默认", "narrow": "窄", "round": "圆体", "serif": "衬线", "mono": "等宽"][raw] ?? raw
    }

    private func choice<T: RawRepresentable & CaseIterable & Hashable>(_ title: String, _ value: Binding<T>) -> some View
    where T.RawValue == String, T.AllCases: RandomAccessCollection {
        LabeledContent(title) {
            Picker(title, selection: value) {
                ForEach(T.allCases, id: \.self) { Text(Self.label($0.rawValue)).tag($0) }
            }
            .pickerStyle(.segmented).frame(maxWidth: 230)
        }
    }
}

/// 日历组件在几张示例壁纸上的样子，拨开关调外观即时变。点壁纸换一张。
private struct Preview: View {
    let library: Library
    @State private var wallpaper = 0

    private static let wallpapers: [[Color]] = [
        [.indigo, .blue, .teal], [.orange, .pink, .purple], [.black, .gray, .black], [.green, .mint, .yellow],
    ]

    var body: some View {
        CalendarFaceView(look: library.look,
                         showSeconds: library.showsSeconds,
                         showLunar: library.showsLunar,
                         showHoliday: library.showsHoliday)
            .padding(18)
            .frame(height: 168)
            .background {
                LinearGradient(colors: Self.wallpapers[wallpaper], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .clipShape(.rect(cornerRadius: 34))
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { wallpaper = (wallpaper + 1) % Self.wallpapers.count } }
            .accessibilityLabel("日历小组件预览")
    }
}
