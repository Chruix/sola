import SwiftUI

@main
struct ChatDemoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    var body: some View {
        WebView()
            .background(Color(uiColor: .systemBackground))
            // 让网页铺满整块屏幕；状态栏、底部安全区、键盘都由页面里的 CSS
            //（env(safe-area-inset-*) / visualViewport）自行处理，原生弹层才能延伸进 Home Indicator 区域。
            .ignoresSafeArea()
    }
}
