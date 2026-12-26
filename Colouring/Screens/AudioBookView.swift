import AVFoundation
import SwiftUI

/// A book that reads itself aloud: the pages turn with the recording. It starts at once, a tap on the page or the big
/// button stops it and starts it again, the two arrows turn a page (the voice jumps there too). No text on the screen.
struct AudioBookView: View {
    let book: AudioBook
    @EnvironmentObject private var router: Router
    @Environment(\.scenePhase) private var scenePhase
    @State private var player: AVAudioPlayer?
    @State private var playing = false
    @State private var page = 0
    /// After an arrow the player needs a moment: until then its time and state are the old ones.
    @State private var settled = Date.distantPast
#if DEBUG
    /// What happened, for the UI test: t = tap on the page, b = big button, 1 to n = arrow to that page, e = the end.
    @State private var trail = ""
#endif
    @State private var pictures: [UIImage] = []

    var body: some View {
        ZStack {
            Cartoon.background.ignoresSafeArea()
            pagesView
            controls
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await run() }
        .onDisappear {
            pause()
            player = nil
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { pause() } }
    }

    /// Lying iPad: the page as big as fits. Standing: across the middle.
    private var pagesView: some View {
        GeometryReader { geo in
            let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
            ZStack {
                ForEach(pictures.indices, id: \.self) { n in
                    Image(uiImage: pictures[n])
                        .resizable()
                        .scaledToFit()
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(Cartoon.ink, lineWidth: 4))
                        .rotation3DEffect(.degrees(n < page ? -90 : 0), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
                        .opacity(n < page - 1 || n > page + 1 ? 0 : 1)
                        .zIndex(Double(-n))
                }
            }
            .padding(16)
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture { note("t"); toggle() }
            .animation(.easeInOut(duration: 0.9), value: page)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("audio-page")
            .accessibilityLabel(pageLabel)
            .accessibilityValue("\(page + 1)/\(book.pages.count)/\(playing ? "play" : "pause")")
        }
    }

    private var controls: some View {
        VStack {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                    .accessibilityIdentifier("back")
            }
            .padding(.top, 20)
            Spacer()
            HStack(alignment: .bottom) {
                button("backward.end.fill", fill: .white, label: "Előző lap", id: "audio-prev") { go(to: page - 1) }
                    .opacity(page > 0 ? 1 : 0)
                    .disabled(page == 0)
                Spacer()
                button(playing ? "pause.fill" : "play.fill", fill: Cartoon.done, label: playing ? "Állj" : "Lejátszás", id: "audio-play") { note("b"); toggle() }
                Spacer()
                button("forward.end.fill", fill: .white, label: "Következő lap", id: "audio-next") { go(to: page + 1) }
                    .opacity(page < book.pages.count - 1 ? 1 : 0)
                    .disabled(page >= book.pages.count - 1)
            }
            .padding(.bottom, 20)
        }
        .padding(.horizontal, 28)
    }

    private func button(_ symbol: String, fill: Color, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            IconGlyph(symbol: symbol, size: 50).frame(width: 72, height: 72)
        }
        .buttonStyle(CartoonButtonStyle(fill: fill, radius: 24))
        .opacity(playing ? 0.45 : 1) // the picture stays visible under it
        .contentShape(Rectangle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var pageLabel: String {
#if DEBUG
        return book.title + " " + trail
#else
        return book.title
#endif
    }

    private func note(_ event: String) {
#if DEBUG
        trail += event
#endif
    }

    // MARK: Sound

    /// Starts the book and keeps the page with the voice until the screen closes.
    private func run() async {
        pictures = book.pages.indices.map { book.picture($0) ?? UIImage() }
        Speech.stop()
        player = try? AVAudioPlayer(contentsOf: book.soundURL)
        try? await Task.sleep(for: .seconds(0.6)) // the screen slides in first
        guard !Task.isCancelled else { return }
        play()
        while !Task.isCancelled {
            if let player, playing, Date() > settled {
                if player.isPlaying {
                    let now = book.page(at: player.currentTime)
                    if now != page { page = now }
                } else {
                    note("e")
                    pause() // the end of the book, or a phone call
                }
            }
            try? await Task.sleep(for: .seconds(0.1))
        }
    }

    private func play() {
        guard let player, player.play() else { return }
        playing = true
        Music.held = true
        UIApplication.shared.isIdleTimerDisabled = true // nobody touches the screen for minutes
    }

    private func pause() {
        guard playing else { return }
        playing = false
        player?.pause()
        UIApplication.shared.isIdleTimerDisabled = false
        Music.held = false
    }

    private func toggle() { playing ? pause() : play() }

    private func go(to n: Int) {
        guard book.pages.indices.contains(n) else { return }
        note("\(n + 1)")
        PackSound.page.play(else: .tap)
        page = n
        guard let player else { return }
        settled = Date().addingTimeInterval(0.4)
        // Jumping while it plays can leave the player silent, so it stops, jumps and starts again.
        player.pause()
        player.currentTime = book.pages[n].start
        if playing { player.play() }
    }
}
