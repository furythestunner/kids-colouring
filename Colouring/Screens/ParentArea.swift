import SwiftUI
import UIKit

/// An easy sum keeps the child out. Parents see Hungarian text; the child never does.
/// (Removed by mistake on 2026-12-14 and brought back: Balázs wants the sum.)
struct ParentGate: View {
    let onClose: () -> Void
    /// What the right sum opens instead of the parents' settings.
    var onUnlock: (() -> Void)? = nil
    @State private var a = Int.random(in: 4...9)
    @State private var b = Int.random(in: 3...9)
    @State private var answer = ""
    @State private var unlocked = false

    var body: some View {
        ZStack {
            AppBackground()
            if unlocked {
                ParentSettings(onClose: onClose)
            } else {
                gate
            }
        }
    }

    private var gate: some View {
        VStack(spacing: 28) {
            HStack {
                Spacer()
                Button { Sound.tap.play(); onClose() } label: {
                    Image("fn_cancel").resizable().frame(width: 44, height: 44).frame(width: 60, height: 60)
                }
                .buttonStyle(CartoonButtonStyle(fill: .white, radius: 22))
                .accessibilityLabel("Bezár")
                .accessibilityIdentifier("parent-close")
            }
            Text("\(a) + \(b) = \(answer.isEmpty ? "?" : answer)")
                .accessibilityIdentifier("parent-sum")
                .font(.fredoka(34, .bold))
                .foregroundStyle(Cartoon.ink)
            let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "OK"]
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(96), spacing: 16), count: 3), spacing: 16) {
                ForEach(keys, id: \.self) { key in
                    Button { press(key) } label: {
                        Text(key)
                            .font(.fredoka(34, .bold))
                            .foregroundStyle(Cartoon.ink)
                            .frame(width: 96, height: 80)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: key == "OK" ? Cartoon.done : key == "⌫" ? Cartoon.sound : .white, radius: 20, edge: 6))
                    .accessibilityIdentifier("key-\(key)")
                }
            }
            .fixedSize()
            Spacer()
        }
        .padding(32)
        .statusBarHidden(true)
    }

    private func press(_ key: String) {
        Sound.tap.play()
        switch key {
        case "⌫":
            if !answer.isEmpty { answer.removeLast() }
        case "OK":
            if Int(answer) == a + b {
                if let onUnlock { onUnlock() } else { unlocked = true }
            } else {
                answer = ""
                a = Int.random(in: 4...9)
                b = Int.random(in: 3...9)
            }
        default:
            if answer.count < 2 { answer += key }
        }
    }
}

enum ParentCategory: String, CaseIterable, Identifiable {
    case sounds
    case games
    case layout
    case themes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sounds: "Hangok"
        case .games: "Játékok és tanulás"
        case .layout: "Elrendezés"
        case .themes: "Témák és app"
        }
    }

    var icon: String {
        switch self {
        case .sounds: "speaker.wave.2.fill"
        case .games: "gamecontroller.fill"
        case .layout: "rectangle.grid.2x2.fill"
        case .themes: "paintpalette.fill"
        }
    }
}

struct ParentSettings: View {
    let onClose: () -> Void
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var sync: ThemeSync
    @AppStorage("dots.count") private var dotsCount = 10
    @AppStorage("sound.on") private var soundOn = true
    @AppStorage("voice.on") private var voiceOn = true
    @AppStorage("voice.english") private var englishPraiseOn = true
    @AppStorage(VoicePack.choiceKey) private var voiceGender = VoicePack.defaultVoice
    @AppStorage("music.on") private var musicOn = true
    @AppStorage("music.volume") private var musicVolume = 0.18
    @AppStorage("pixel.keys") private var pixelKeys = PixelKeys.shapes.rawValue
    @State private var selection: ParentCategory? = .sounds
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var askResetLearning = false
    @State private var askRemoveToken = false
    @State private var tracedCount = StickerBook.items.filter { $0.hasPrefix("trace:") }.count
    @AppStorage(LearnSettings.bigNumbersKey) private var bigNumbers = false
    @AppStorage(LearnSettings.lettersKey) private var letterSet = ""
    @AppStorage(ScratchSettings.shareKey) private var scratchShare = ScratchSettings.defaultShare
    @AppStorage("hand.left") private var leftHanded = false
    @AppStorage(MenuOrder.drawingKey) private var drawingOrder = ""
    @AppStorage(MenuOrder.tasksKey) private var taskOrder = ""
    @StateObject private var update = UpdateCheck()
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(ParentCategory.allCases, selection: $selection) { category in
                NavigationLink(value: category) {
                    Label(category.title, systemImage: category.icon)
                }
                .accessibilityIdentifier("parent-cat-\(category.rawValue)")
            }
            .navigationTitle("Szülői beállítások")
            .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
        } detail: {
            NavigationStack {
                Form {
                    switch selection ?? .sounds {
                    case .sounds: soundsSections
                    case .games: gamesSections
                    case .layout: layoutSections
                    case .themes: themesSections
                    }
                }
                .navigationTitle((selection ?? .sounds).title)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Kész") { onClose() }
                            .accessibilityIdentifier("parent-done")
                    }
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .task { update.run() }
        .onDisappear { update.cancel() }
    }

    @ViewBuilder
    private var soundsSections: some View {
        Section("Hangok") {
            Toggle("Hangeffektek", isOn: $soundOn)
                .accessibilityIdentifier("sound-on")
                .onChange(of: soundOn) { _, on in
                    if on { Sound.setEffectsMuted(false) } else { SoundBank.shared.refreshBackground() }
                }
            if soundOn && Sound.effectsMuted {
                Text("A rajzolás Hang panelján jelenleg némítva van.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Toggle("Beszéd (számok, betűk, szavak)", isOn: $voiceOn)
                .accessibilityIdentifier("voice-on")
            if voiceOn {
                Picker("Mesélő hang", selection: $voiceGender) {
                    Text("Női").tag("female")
                    Text("Férfi").tag("male")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("voice-gender")
                Text(voicePackStatus)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("voice-pack-status")
                Toggle("Angol dicséret is (néha)", isOn: $englishPraiseOn)
                    .accessibilityIdentifier("voice-english")
            }
            if voiceOn && !Speech.hasHungarianVoice {
                Text("Nincs magyar hang telepítve. Beállítások > Kisegítő lehetőségek > Felolvasott tartalom > Hangok > Magyar.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Toggle("Háttérzene", isOn: $musicOn)
                .onChange(of: musicOn) { _, on in
                    if on { Sound.setMusicMuted(false) }
                    Music.settingsChanged()
                }
                .accessibilityIdentifier("music-on")
            if musicOn && Sound.musicMuted {
                Text("Jelenleg némítva van (a főmenü hangjegyével vagy a rajzolás Hang panelján).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if musicOn {
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                    Slider(value: $musicVolume, in: 0.05...0.6)
                        .onChange(of: musicVolume) { _, _ in Music.settingsChanged() }
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                }
            }
            Text("A némító kapcsoló és a hangerő gombok is hatnak rájuk. A letöltött mesélő hangok Wi-Fin érkeznek a témákkal; "
                 + "hiányukban az iPad magyar hangja szólal meg.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var gamesSections: some View {
        Section("Tanulás") {
            Toggle(isOn: $bigNumbers) {
                Text("Nagyobb számok is")
                Text(bigNumbers ? "Számok 0-tól 100-ig, Párosító 1-től 10-ig" : "Számok 0-tól 10-ig, Párosító 1-től 5-ig")
            }
            .accessibilityIdentifier("big-numbers")
            NavigationLink { LetterSetSettings() } label: {
                LabeledContent("Betűkészlet", value: letterSet.isEmpty ? "Minden betű" : letterSet)
            }
            .accessibilityIdentifier("letter-set")
            Button("Számok és betűk előrehaladásának törlése (\(tracedCount))", role: .destructive) {
                askResetLearning = true
            }
            .disabled(tracedCount == 0)
            .accessibilityIdentifier("reset-learning")
            .confirmationDialog("Törlöd a kész számok és betűk pipáit?", isPresented: $askResetLearning,
                                titleVisibility: .visible) {
                Button("Törlés", role: .destructive) {
                    StickerBook.remove(prefix: "trace:")
                    tracedCount = 0
                }
            } message: {
                Text("A rajzok megmaradnak.")
            }
        }
        Section("Pontösszekötő") {
            Stepper("Pontok száma: \(dotsCount)", value: $dotsCount, in: 5...40)
        }
        Section("Kaparós kép") {
            Picker("Mennyit kell lekaparni", selection: $scratchShare) {
                ForEach(ScratchSettings.shares.indices, id: \.self) { i in
                    Text(ScratchSettings.shares[i].label).tag(ScratchSettings.shares[i].share)
                }
            }
        }
        Section("Pixel játék jelei") {
            Picker("Jelek a négyzeteken", selection: $pixelKeys) {
                Text("Formák").tag(PixelKeys.shapes.rawValue)
                Text("Számok").tag(PixelKeys.numbers.rawValue)
                Text("Betűk").tag(PixelKeys.letters.rawValue)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("pixel-keys")
        }
    }

    @ViewBuilder
    private var layoutSections: some View {
        Section("Elrendezés") {
            Toggle("Balkezes (eszközök jobb oldalon)", isOn: $leftHanded)
                .accessibilityIdentifier("left-handed")
            NavigationLink("Főmenü kártyái") { MenuCardSettings() }
                .accessibilityIdentifier("menu-cards")
            Button("Menü eredeti sorrendje") {
                drawingOrder = ""
                taskOrder = ""
            }
            .disabled(drawingOrder.isEmpty && taskOrder.isEmpty)
            .accessibilityIdentifier("reset-menu-order")
            Text("A főmenüben a kártyák áthelyezhetők: tartsd nyomva az egyiket, és húzd az új helyére.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var themesSections: some View {
        Section("Témák letöltése") {
            LabeledContent("Kulcs", value: sync.hasToken ? "Megvan" : "Nincs")
            Button("Kulcs beillesztése a vágólapról") {
                if let text = UIPasteboard.general.string { sync.setToken(text) }
            }
            .accessibilityIdentifier("paste-token")
            Button("Frissítés most") { sync.run(library: library, force: true) }
                .disabled(sync.running)
                .accessibilityIdentifier("sync-now")
            if sync.running { ProgressView() }
            if !sync.status.isEmpty { Text(sync.status).foregroundStyle(.secondary) }
            if let last = sync.lastSync {
                LabeledContent("Utolsó sikeres frissítés",
                               value: last.formatted(date: .abbreviated, time: .shortened))
            }
            if sync.hasToken {
                Button("Kulcs törlése", role: .destructive) { askRemoveToken = true }
                    .confirmationDialog("Biztosan törlöd a kulcsot?", isPresented: $askRemoveToken,
                                        titleVisibility: .visible) {
                        Button("Kulcs törlése", role: .destructive) { sync.removeToken() }
                    }
            }
            NavigationLink {
                List(library.themes) { theme in
                    LabeledContent(theme.name, value: "\(theme.sheets.count) kép")
                }
                .navigationTitle("Témák a készüléken")
            } label: {
                LabeledContent("Témák a készüléken", value: "\(library.themes.count) téma")
            }
            .accessibilityIdentifier("themes-list")
        }
        Section("Alkalmazás") {
            LabeledContent("Verzió", value: Self.versionText)
            switch update.state {
            case .idle, .checking:
                HStack {
                    Text("Új verzió keresése…").foregroundStyle(.secondary)
                    Spacer()
                    ProgressView()
                }
            case .upToDate:
                Label("Ez a legújabb verzió.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .available(let latest):
                VStack(alignment: .leading, spacing: 6) {
                    Label("Új verzió: \(latest.version) (\(latest.build))", systemImage: "arrow.down.circle.fill")
                        .foregroundStyle(.orange)
                        .font(.headline)
                    if !latest.notes.isEmpty {
                        Text(latest.notes).foregroundStyle(.secondary)
                    }
                    Text("Az AltStore-ban: My Apps, majd Update a Színező mellett. A PC legyen bekapcsolva, és fusson az AltServer.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button("AltStore megnyitása") { openURL(UpdateCheck.altStore) }
                    .accessibilityIdentifier("open-altstore")
            case .failed:
                Button("Nem sikerült ellenőrizni. Újra") { update.run() }
            }
        }
    }

    private var voicePackStatus: String {
        _ = sync.running
        _ = sync.lastSync
        let counts = VoicePack.downloadedCounts()
        let parts: [String] = [("female", "Női"), ("male", "Férfi")].compactMap { id, label in
            guard let n = counts[id], n > 0 else { return nil }
            return "\(label) (\(n) hang)"
        }
        if parts.isEmpty {
            return "Még nincs letöltve (az iPad hangja és a régi felvételek szólnak). Fent koppints a Frissítés most gombra!"
        }
        return "Letöltve: \(parts.joined(separator: ", "))."
    }

    private static var versionText: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}
