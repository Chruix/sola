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
            .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}
