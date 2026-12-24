// 来源：sennnen/plain（MIT，见 LICENSE-plain.txt）的存取骨架；
// v3.51 设置全删，主 App 只剩日历预览与版本号，不再读写设置存档。
import SwiftUI
import WidgetKit

@main
struct PlainApp: App {
    var body: some Scene {
        WindowGroup {
            EditorView()
                .task { redrawAfterUpdate() }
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
