import SwiftUI

@main
struct EnglishPrepApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(store)
        }
    }
}
