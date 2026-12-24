// 主 App 页面（v3.51 设置全删：背景色等设置项真机完全无效果，
// 用户令全部去掉，只留日历组件预览与版本号；组件固定默认样子、透明背景）。
import SwiftUI

struct EditorView: View {
    var body: some View {
        NavigationStack {
            List {
                Section { Preview() }
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)

                Section {
                    Text("版本 3.52")
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("日历")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// 日历组件在几张示例壁纸上的样子，与桌面组件默认样子一致。点壁纸换一张。
private struct Preview: View {
    @State private var wallpaper = 0

    private static let wallpapers: [[Color]] = [
        [.indigo, .blue, .teal], [.orange, .pink, .purple], [.black, .gray, .black], [.green, .mint, .yellow],
    ]

    var body: some View {
        CalendarFaceView(look: Look(),
                         showSeconds: true,
                         showLunar: true,
                         showHoliday: true)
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
