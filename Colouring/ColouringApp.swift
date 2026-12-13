import SwiftUI

@main
struct ColouringApp: App {
    var body: some Scene {
        WindowGroup {
            TestCanvasView()
                .persistentSystemOverlays(.hidden)
        }
    }
}
