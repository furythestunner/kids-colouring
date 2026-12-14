import SwiftUI
import UIKit

/// Every picture of one home folder, theme after theme. Tapping a picture opens it
/// (mode picker once there are more modes).
struct SheetGridView: View {
    /// Either a whole home group (basic folder) or one theme.
    private let group: ThemeGroup?
    private let themeID: String?

    init(group: ThemeGroup) {
        self.group = group
        self.themeID = nil
    }

    init(themeID: String) {
        self.group = nil
        self.themeID = themeID
    }

    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var favourites: Favourites
    @State private var pickingFor: (theme: Theme, sheet: SheetInfo)?
    /// True when the open sheet is simple enough for the part game (the fifth icon).
    @State private var partsOK = false

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 24) {
                    // Identifiers count across the whole folder: "sheet-0" is the folder's first picture.
                    ForEach(Array(items.enumerated()), id: \.element.key) { index, item in
                        ZStack(alignment: .topTrailing) {
                            Button { Sound.tap.play(); open(theme: item.theme, sheet: item.sheet) } label: {
                                ThumbView(url: item.theme.url(for: item.sheet.thumb))
                                    .aspectRatio(4 / 3, contentMode: .fit)
                                    .card()
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityIdentifier("sheet-\(index)")
                            heart(for: item.key, index: index)
                        }
                    }
                }
                .padding(28)
            }
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .overlay {
            if let pick = pickingFor {
                ModePicker(
                    modes: GameMode.available + (partsOK ? [.parts] : []),
                    onPick: { mode in
                        pickingFor = nil
                        router.go(.colouring(.new(themeID: pick.theme.id, sheetID: pick.sheet.id, mode: mode)))
                    },
                    onClose: { pickingFor = nil })
            }
        }
    }

    /// The folder's pictures, theme after theme in library order.
    private var items: [(theme: Theme, sheet: SheetInfo, key: String)] {
        let all = library.themes.filter { theme -> Bool in
            if let themeID { return theme.id == themeID }
            return theme.group == group
        }
            .flatMap { theme in theme.sheets.map { (theme, $0, theme.id + "/" + $0.id) } }
        // Hearted pictures first, the rest keep their order.
        return all.filter { favourites.contains($0.key) } + all.filter { !favourites.contains($0.key) }
    }

    /// The heart in the card's corner: tap to mark or unmark a favourite. Hearted pictures move to the front.
    private func heart(for key: String, index: Int) -> some View {
        let on = favourites.contains(key)
        return Button {
            Sound.tap.play()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { favourites.toggle(key) }
        } label: {
            Image(systemName: on ? "heart.fill" : "heart")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(on ? Color.red : Color(white: 0.55))
                .frame(width: 64, height: 64)
                .background(Circle().fill(Color.white.opacity(0.9)))
                .padding(8)
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("heart-\(index)")
    }

    private func open(theme: Theme, sheet: SheetInfo) {
        if GameMode.available.count == 1 {
            router.go(.colouring(.new(themeID: theme.id, sheetID: sheet.id, mode: GameMode.available[0])))
        } else {
            pickingFor = (theme, sheet)
            partsOK = PartsCheck.cached(theme: theme.id, sheet: sheet.id) ?? false
            let url = theme.url(for: sheet.image)
            Task {
                let ok = await PartsCheck.run(theme: theme.id, sheet: sheet.id, url: url)
                if pickingFor?.sheet.id == sheet.id && pickingFor?.theme.id == theme.id {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { partsOK = ok }
                }
            }
        }
    }
}

/// Big game icons: six for every sheet, a seventh (part game) on simple sheets.
struct ModePicker: View {
    let modes: [GameMode]
    let onPick: (GameMode) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea().onTapGesture(perform: onClose)
            HStack(spacing: modes.count > 6 ? 14 : modes.count > 4 ? 20 : 28) {
                ForEach(modes, id: \.self) { mode in
                    let side: CGFloat = modes.count > 6 ? 112 : modes.count > 4 ? 124 : 140
                    let accent = mode == .parts ? Color(red: 0.25, green: 0.6, blue: 0.95) : Color.purple
                    Button { Sound.tap.play(); onPick(mode) } label: {
                        VStack(spacing: 8) {
                            // A small example picture of what the game does (Balázs, 2026-12-14).
                            ModePreview(mode: mode)
                                .padding(12)
                                .frame(width: side, height: side)
                                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(white: 0.97)))
                                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(accent, lineWidth: 4))
                            Text(mode.label)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(white: 0.35))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(width: side)
                        }
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("mode-\(mode.rawValue)")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(36)
            .background(RoundedRectangle(cornerRadius: 40).fill(Color.white))
        }
    }
}

/// Is a sheet simple enough for the part game? Worked out once per sheet, off the main thread, then kept.
enum PartsCheck {
    private static func key(_ theme: String, _ sheet: String) -> String { "parts.simple.v1.\(theme).\(sheet)" }

    static func cached(theme: String, sheet: String) -> Bool? {
        UserDefaults.standard.object(forKey: key(theme, sheet)) as? Bool
    }

    static func run(theme: String, sheet: String, url: URL) async -> Bool {
        if let known = cached(theme: theme, sheet: sheet) { return known }
        let path = url.path
        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let line = UIImage(contentsOfFile: path)?.cgImage,
                  let map = RegionMap.build(lineArt: line) else { return false }
            return map.bodyParts().isSimple
        }.value
        UserDefaults.standard.set(ok, forKey: key(theme, sheet))
        return ok
    }
}
