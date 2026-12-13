import SwiftUI
import UIKit

/// An easy sum keeps the child out. Parents see Hungarian text; the child never does.
struct ParentGate: View {
    let onClose: () -> Void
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
                RoundIconButton(symbol: "xmark", size: 60, fill: .gray) { onClose() }
                    .accessibilityIdentifier("parent-close")
            }
            Text("\(a) + \(b) = \(answer.isEmpty ? "?" : answer)")
                .font(.system(size: 64, weight: .heavy, design: .rounded))
            let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "OK"]
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(96), spacing: 16), count: 3), spacing: 16) {
                ForEach(keys, id: \.self) { key in
                    Button { press(key) } label: {
                        Text(key)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .frame(width: 96, height: 80)
                            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityIdentifier("key-\(key)")
                }
            }
            .fixedSize()
            Spacer()
        }
        .padding(32)
    }

    private func press(_ key: String) {
        switch key {
        case "⌫":
            if !answer.isEmpty { answer.removeLast() }
        case "OK":
            if Int(answer) == a + b {
                unlocked = true
            } else {
                answer = ""
                a = Int.random(in: 4...9)
                b = Int.random(in: 3...9)
            }
        default:
            if answer.count < 3 { answer += key }
        }
    }
}

struct ParentSettings: View {
    let onClose: () -> Void
    @EnvironmentObject private var library: ThemeLibrary
    @EnvironmentObject private var sync: ThemeSync
    @AppStorage("dots.count") private var dotsCount = 10

    var body: some View {
        NavigationStack {
            Form {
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
                        Button("Kulcs törlése", role: .destructive) { sync.removeToken() }
                    }
                }
                Section("Pontösszekötő") {
                    Stepper("Pontok száma: \(dotsCount)", value: $dotsCount, in: 5...20)
                }
                Section("Témák a készüléken") {
                    ForEach(library.themes) { theme in
                        LabeledContent(theme.name, value: "\(theme.sheets.count) kép")
                    }
                }
                Section("Alkalmazás") {
                    LabeledContent("Verzió", value: Self.versionText)
                }
            }
            .navigationTitle("Szülői beállítások")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kész") { onClose() }
                }
            }
        }
    }

    private static var versionText: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}
