import SwiftUI

@main
struct RobotHandApp: App {
    @StateObject private var web: WebHost
    @StateObject private var ar: ARModel

    init() {
        let host = WebHost()
        _web = StateObject(wrappedValue: host)
        _ar = StateObject(wrappedValue: ARModel(web: host))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(ar)
                .environmentObject(web)
                .preferredColorScheme(.dark)
        }
    }
}
