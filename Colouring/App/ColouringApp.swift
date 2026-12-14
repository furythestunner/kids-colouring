import SwiftUI

@main
struct ColouringApp: App {
    @StateObject private var library = ThemeLibrary()
    @StateObject private var store = ArtworkStore()
    @StateObject private var router = Router()
    @StateObject private var sync = ThemeSync()
    @StateObject private var favourites = Favourites()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(store)
                .environmentObject(router)
                .environmentObject(sync)
                .environmentObject(favourites)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        sync.run(library: library)
                        Music.start()
                    } else if phase == .background {
                        Music.pause()
                    }
                }
                .task {
                    sync.run(library: library)
                    Music.start()
                }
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
                    case .folder(let group):
                        if group == .characters {
                            ThemeFoldersView(family: nil)
                        } else {
                            SheetGridView(group: group)
                        }
                    case .family(let name):
                        ThemeFoldersView(family: name)
                    case .theme(let id):
                        SheetGridView(themeID: id)
                    case .menu(let section):
                        HomeView(section: section)
                    case .gallery:
                        GalleryView()
                    case .colouring(let ref):
                        ColouringScreen(ref: ref)
                    case .pixelList:
                        PixelListView()
                    case .pixel(let id):
                        PixelGameView(pictureID: id)
                    case .learn(let kind):
                        LearnListView(kind: kind)
                    case .trace(let text):
                        TraceView(text: text)
                            .id(text) // "next" builds a fresh screen
                    case .scratch:
                        ScratchView()
                    case .mirrorMenu:
                        MirrorMenuView()
                    }
                }
        }
    }
}
