import SwiftUI

@main
struct ColouringApp: App {
    @StateObject private var library = ThemeLibrary()
    @StateObject private var store = ArtworkStore()
    @StateObject private var router = Router()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(store)
                .environmentObject(router)
                .persistentSystemOverlays(.hidden)
                .statusBarHidden(true)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        NavigationStack(path: $router.path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .theme(let id):
                        SheetGridView(themeID: id)
                    case .gallery:
                        GalleryView()
                    case .colouring(let ref):
                        ColouringScreen(ref: ref)
                    }
                }
        }
    }
}
