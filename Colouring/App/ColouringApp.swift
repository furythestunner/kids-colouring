import SwiftUI

@main
struct ColouringApp: App {
    @StateObject private var library = ThemeLibrary()
    @StateObject private var favourites = Favourites()
    @StateObject private var store = ArtworkStore()
    @StateObject private var router = Router()
    @StateObject private var sync = ThemeSync()
    @Environment(\.scenePhase) private var scenePhase

    init() { Cartoon.registerFonts() }

    var body: some Scene {
        WindowGroup {
            Group {
                if UserDefaults.standard.bool(forKey: "test.mascots") {
                    MascotPreview()
                } else if let kind = UserDefaults.standard.string(forKey: "test.party") {
                    PartyPreview(kind: kind)
                } else {
                    RootView()
                }
            }
                .environmentObject(library)
                .environmentObject(favourites)
                .environmentObject(store)
                .environmentObject(router)
                .environmentObject(sync)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        keepAwake()
                        Speech.refreshVoice()
                        SoundBank.shared.reactivateSession()
                        sync.run(library: library)
                    } else if phase == .inactive {
                        Sound.scrubEnd()
                    } else if phase == .background {
                        Sound.scrubEnd()
                        Speech.stop()
                        SoundBank.shared.pauseBackground()
                        Music.pause()
                    }
                }
                .task {
                    keepAwake()
                    sync.run(library: library)
                    Music.start()
                }
                .persistentSystemOverlays(.hidden)
                .statusBarHidden(true)
        }
    }

    /// The iPad does not sleep or lock by itself while the app is on the screen (Balázs, 2026-12-30). iOS ignores this
    /// once the app is left, so the iPad's own Auto-Lock works everywhere else.
    private func keepAwake() { UIApplication.shared.isIdleTimerDisabled = true }
}

struct RootView: View {
    @EnvironmentObject private var router: Router
    /// The welcome screen shows once per launch (UI tests switch it off with -test.noWelcome YES).
    @State private var showWelcome = !UserDefaults.standard.bool(forKey: "test.noWelcome")
    /// The mascot that dances along the bottom of the main menu when it opens.
    @State private var greeting: MenuGreeting?

    var body: some View {
        NavigationStack(path: $router.path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .modeHome(let mode):
                        ModeFoldersView(mode: mode)
                    case .folder(let group, let mode):
                        ThemeFoldersView(group: group, family: nil, mode: mode)
                    case .family(let name, let mode):
                        ThemeFoldersView(family: name, mode: mode)
                    case .theme(let id, let mode):
                        SheetGridView(themeID: id, mode: mode)
                    case .easyNumbers:
                        SheetGridView()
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
                    case .countGame:
                        CountGameView()
                    case .pairs:
                        ParosView()
                    case .puzzleList:
                        PuzzlePickerView()
                    case .puzzle(let source):
                        PuzzleBoardView(source: source)
                    case .jigsawList:
                        JigsawPickerView()
                    case .jigsaw(let source, let level):
                        JigsawView(source: source, level: level)
                    case .memory:
                        MemoryView()
                    case .maze:
                        MazeView()
                    case .colourMix:
                        ColourMixView()
                    case .whatNext:
                        WhatNextView()
                    case .balloons:
                        BalloonGameView()
                    case .railway:
                        RailwayView()
                    case .dressUp:
                        DressUpView()
                    case .stickerScene:
                        StickerSceneView()
                    case .aquarium:
                        AquariumView()
                    case .stories:
                        StoryShelfView()
                    case .story(let id):
                        if let story = Story.all.first(where: { $0.id == id }) { StoryView(story: story) }
                    case .bookSeries(let name):
                        BookSeriesView(name: name)
                    case .audioBook(let id):
                        if let book = AudioBook.all().first(where: { $0.id == id }) { AudioBookView(book: book) }
                    case .scribblePet:
                        ScribblePetView()
                    case .scratch:
                        ScratchGameView()
                    case .letterHunt:
                        LetterHuntView()
                    case .mirrorMenu:
                        MirrorMenuView()
                    case .soundQuiz:
                        SoundQuizView()
                    }
                }
        }
        // Home: jumps straight to the main menu from deep screens, left of the Back button (top right).
        // The drawing screen has its own Home button in its function column.
        .overlay(alignment: .topTrailing) {
            if router.path.count >= 2, !showsOwnHome, !router.levelsOpen {
                RoundIconButton(symbol: "house.fill", fill: .white, label: "Főoldal") { Speech.stop(); router.home() }
                    .accessibilityIdentifier("home")
                    .padding(.trailing, 28 + 72 + 16)
                    .padding(.top, 20)
                    .transition(.opacity)
            }
        }
        .overlay {
            if let greeting, router.path.isEmpty {
                MenuGreetingView(greeting: greeting) { if self.greeting == greeting { self.greeting = nil } }
                    .id(greeting.id)
            }
        }
        .overlay {
            if showWelcome {
                WelcomeView { showWelcome = false; greeting = MenuGreeting.next() }
                    .transition(.identity)
            }
        }
        .onAppear { if !showWelcome { greeting = MenuGreeting.next() } }
        .onChange(of: router.path.isEmpty) { _, home in
            greeting = home && !showWelcome ? MenuGreeting.next() : nil
        }
    }

    private var showsOwnHome: Bool {
        switch router.path.last {
        case .colouring, .trace, .countGame, .learn, .pixel: return true
        default: return false
        }
    }
}
