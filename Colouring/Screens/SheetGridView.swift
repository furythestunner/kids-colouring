import SwiftUI

/// The pictures of one theme. Tapping a picture opens it (mode picker once there are more modes).
struct SheetGridView: View {
    let themeID: String
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var router: Router
    @State private var pickingFor: SheetInfo?

    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 24)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundIconButton(symbol: "chevron.backward") { router.back() }
                    .accessibilityIdentifier("back")
                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)

            if let theme = library.theme(id: themeID) {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(Array(theme.sheets.enumerated()), id: \.element.id) { index, sheet in
                            Button { Sound.tap.play(); open(theme: theme, sheet: sheet) } label: {
                                ThumbView(url: theme.url(for: sheet.thumb))
                                    .aspectRatio(4 / 3, contentMode: .fit)
                                    .card()
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityIdentifier("sheet-\(index)")
                        }
                    }
                    .padding(28)
                }
            }
        }
        .background(AppBackground())
        .toolbar(.hidden, for: .navigationBar)
        .overlay {
            if let sheet = pickingFor, let theme = library.theme(id: themeID) {
                ModePicker(
                    onPick: { mode in
                        pickingFor = nil
                        router.go(.colouring(.new(themeID: theme.id, sheetID: sheet.id, mode: mode)))
                    },
                    onClose: { pickingFor = nil })
            }
        }
    }

    private func open(theme: Theme, sheet: SheetInfo) {
        if GameMode.available.count == 1 {
            router.go(.colouring(.new(themeID: theme.id, sheetID: sheet.id, mode: GameMode.available[0])))
        } else {
            pickingFor = sheet
        }
    }
}

/// Four big game icons. Only modes that are built show up.
struct ModePicker: View {
    let onPick: (GameMode) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea().onTapGesture(perform: onClose)
            HStack(spacing: 28) {
                ForEach(GameMode.available, id: \.self) { mode in
                    VStack(spacing: 8) {
                        RoundIconButton(symbol: mode.symbol, size: 130, fill: .purple) { onPick(mode) }
                            .accessibilityIdentifier("mode-\(mode.rawValue)")
                        Text(mode.label)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(white: 0.35))
                    }
                }
            }
            .padding(36)
            .background(RoundedRectangle(cornerRadius: 40).fill(Color.white))
        }
    }
}
