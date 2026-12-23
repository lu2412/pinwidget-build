// 来源：sennnen/plain（MIT，见 LICENSE-plain.txt）的存取骨架；
// v3.42 启动器去掉，只剩组件设置，改动存 App Group、回后台刷新组件。
import SwiftUI
import WidgetKit

@main
struct PlainApp: App {
    @State private var library = Library.load()
    @State private var shown = Library.load() // what the widgets were last told to draw
    @State private var reloadTask: Task<Void, Never>?
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            EditorView(library: $library)
                .task { redrawAfterUpdate() }
                .onChange(of: library) { _, new in
                    new.save()
                    // 实时：改背景色/开关/倒计时事件立刻刷桌面组件，不等回后台。
                    // 自选色拖动会连发，300ms 防抖合并成一次。
                    reloadTask?.cancel()
                    reloadTask = Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        guard !Task.isCancelled else { return }
                        WidgetCenter.shared.reloadAllTimelines()
                        shown = library
                    }
                }
                .onChange(of: phase) { _, new in
                    guard new == .background else { return }
                    if library != shown { WidgetCenter.shared.reloadAllTimelines(); shown = library }
                }
        }
    }

    /// iOS can keep showing what the previous version drew, so the first run of each build asks for a redraw.
    private func redrawAfterUpdate() {
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        guard Library.defaults.string(forKey: "drawnBuild") != build else { return }
        WidgetCenter.shared.reloadAllTimelines()
        Library.defaults.set(build, forKey: "drawnBuild")
    }
}
