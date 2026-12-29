import SwiftUI
import UIKit

/// A covered sheet; rubbing the cover off with one of five tools shows the picture in the character's real colours (rainbow bands when the sheet has no colour map).
struct ScratchView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var library: ThemeLibrary
    @AppStorage(ScratchSettings.toolKey) private var toolName = ScratchTool.night.rawValue
    @AppStorage(ScratchSettings.sizeKey) private var size = 1
    @AppStorage(ScratchSettings.shareKey) private var share = ScratchSettings.defaultShare
    @State private var pick: (theme: Theme, sheet: SheetInfo)?
    @State private var round = 0
    @State private var party: Celebration?
    @State private var revealed = false
    @State private var lineArt: CGImage?
    /// The sheet's real colours, ready to show under the cover (nil: rainbow bands instead).
    @State private var coloured: CGImage?
    @State private var ready = false

    private var tool: ScratchTool { ScratchTool(rawValue: toolName) ?? .night }
    private var radius: CGFloat { ScratchSettings.radii[min(max(size, 0), ScratchSettings.radii.count - 1)] }

    var body: some View {
        GeometryReader { space in
            screen(wide: space.size.width > space.size.height)
                .frame(width: space.size.width, height: space.size.height)
        }
            .toolbar(.hidden, for: .navigationBar)
            .animation(.spring(response: 0.35), value: revealed)
            .onAppear { if pick == nil { next() } }
            .task(id: round) { await prepare() }
    }

    /// Lying: the tools stand left of the board. Standing: they are in a row above it. One layout for both, so
    /// turning the iPad keeps the scratched picture.
    private func screen(wide: Bool) -> some View {
        let around = wide ? AnyLayout(HStackLayout(spacing: 20)) : AnyLayout(VStackLayout(spacing: 16))
        let tools = wide ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
        return ZStack {
            AppBackground()
            VStack(spacing: 16) {
                // Header row above the board so scrubbing the top-right corner never taps Back.
                HStack(spacing: 14) {
                    ForEach(ScratchSettings.radii.indices, id: \.self, content: sizeButton)
                    Spacer()
                    if revealed {
                        RoundIconButton(symbol: "arrow.right", size: 90, fill: Cartoon.done, label: "Következő") {
                            next()
                        }
                        .accessibilityIdentifier("scratch-next")
                        .transition(.scale.combined(with: .opacity))
                    }
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 90)

                around {
                    tools {
                        ForEach(ScratchTool.allCases, content: toolButton)
                    }
                    Group {
                        if let pick, ready, let line = lineArt {
                            ScratchHost(lineArt: line, picture: coloured, tool: tool, radius: radius, doneShare: share) {
                                revealed = true
                                StickerBook.add("scratch:\(pick.sheet.id)")
                                Sound.fanfare.play()
                                party = Celebration.random()
                                Speech.praise(.drawing, interrupt: false)
                            }
                            .id(round)
                            // The board has exactly the sheet's shape, centred, in the same cartoon frame as the other screens.
                            .aspectRatio(ScratchSurface.aspect(of: line), contentMode: .fit)
                            // A new sheet replaces the old one at once: no fade, so no picture shows before its cover.
                            .transition(.identity)
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .accessibilityIdentifier("scratch-board")
                            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: 3).allowsHitTesting(false))
                            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Cartoon.ink).offset(x: 8, y: 8).allowsHitTesting(false))
                        } else {
                            ProgressView()
                                .scaleEffect(1.6)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 16)

            if let party {
                CelebrationOverlay(party: party) { if self.party?.id == party.id { self.party = nil } }
                    .id(party.id)
            }
        }
    }

    private func toolButton(_ t: ScratchTool) -> some View {
        Button {
            guard t != tool else { return }
            toolName = t.rawValue
            if !Sound.rub(t, hold: 0.6) { Sound.tap.play() }
        } label: {
            Image(t.icon)
                .resizable()
                .scaledToFit()
                .frame(width: 58, height: 58)
                .frame(width: 74, height: 74)
        }
        .buttonStyle(CartoonButtonStyle(fill: tool == t ? Cartoon.selected : .white, radius: 24, selected: tool == t))
        .accessibilityLabel(t.label)
        .accessibilityIdentifier("scratch-tool-\(t.rawValue)")
    }

    private func sizeButton(_ i: Int) -> some View {
        Button {
            Sound.tap.play()
            size = i
        } label: {
            Circle()
                .fill(Cartoon.ink)
                .frame(width: [12, 22, 36][i], height: [12, 22, 36][i])
                .frame(width: 60, height: 60)
        }
        .buttonStyle(CartoonButtonStyle(fill: size == i ? Cartoon.selected : .white, radius: 20, selected: size == i))
        .accessibilityLabel(["Kicsi", "Közepes", "Nagy"][i])
        .accessibilityIdentifier("scratch-size-\(i)")
    }

    /// Paints the picture in the character's real colours (off the main thread). Sheets without a colour map
    /// keep the rainbow bands.
    private func prepare() async {
        guard let pick else { return }
        let url = pick.theme.url(for: pick.sheet.image)
        let map = pick.sheet.colours
        let barrierURL = pick.sheet.barrier.map { pick.theme.url(for: $0) }
        let (line, image): (CGImage?, CGImage?) = await Task.detached(priority: .userInitiated) {
            guard let line = UIImage(contentsOfFile: url.path)?.cgImage else { return (nil, nil) }
            guard let map, !map.isEmpty else { return (line, nil) }
            let barrier = barrierURL.flatMap { UIImage(contentsOfFile: $0.path)?.cgImage }
            let painted = RegionMap.build(lineArt: line, barrier: barrier, sameColour: map, forPicture: true)?
                .colouredPicture(lineArt: line, colours: map)
            return (line, painted)
        }.value
        guard !Task.isCancelled else { return }
        lineArt = line
        coloured = image
        ready = true
    }

    /// A random character sheet (Disney, Bluey and the other downloaded themes), not the same as the last one.
    /// The simple built-in pictures come only when no character theme is on the iPad yet.
    private func next() {
        let characters = sheets(in: library.themes.filter { $0.group == .characters })
        let all = characters.isEmpty ? sheets(in: library.themes) : characters
        let choices = all.filter { $0.1.id != pick?.sheet.id }
        var t = Transaction(animation: nil)
        t.disablesAnimations = true
        withTransaction(t) {
            if let c = choices.randomElement() ?? all.randomElement() {
                pick = (c.0, c.1)
            }
            revealed = false
            ready = false
            coloured = nil
            round += 1
        }
    }

    private func sheets(in themes: [Theme]) -> [(Theme, SheetInfo)] {
        themes.flatMap { theme in theme.sheets.map { (theme, $0) } }
    }
}
