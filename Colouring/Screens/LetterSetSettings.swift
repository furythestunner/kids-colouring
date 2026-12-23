import SwiftUI

/// Parents' menu: the letters that Betűk, Betűvadászat, Lufipukkasztó and Párosító use. Nothing chosen: every letter.
struct LetterSetSettings: View {
    @AppStorage(LearnSettings.lettersKey) private var stored = ""
    /// Only for picking its letters; the name itself is not saved.
    @State private var name = ""

    private let columns = [GridItem(.adaptive(minimum: 72), spacing: 12)]

    var body: some View {
        let chosen = LearnSettings.chosen(in: stored)
        Form {
            Section {
                TextField("Név vagy szó", text: $name)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("letter-name")
                Button("Csak ennek a betűi") {
                    stored = LearnSettings.stored(LearnSettings.lettersInName(name))
                    name = ""
                }
                .disabled(LearnSettings.lettersInName(name).isEmpty)
                .accessibilityIdentifier("letter-name-use")
            } header: {
                Text("Név betűi")
            } footer: {
                Text("Ez lecseréli a lenti választást. A nevet az app nem menti el.")
            }
            Section {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Alphabet.all) { letter in chip(letter.text, on: chosen.contains(letter.text)) }
                }
                .padding(.vertical, 6)
                Button("Minden betű") { stored = "" }
                    .disabled(chosen.isEmpty)
                    .accessibilityIdentifier("letters-all")
            } header: {
                Text(chosen.isEmpty ? "Betűk: mind" : "Betűk: \(chosen.count) kiválasztva")
            } footer: {
                Text("Koppints azokra a betűkre, amelyekkel játszani szeretnétek. Ha egy sincs kiválasztva, minden betű szerepel. "
                     + "Ha háromnál kevesebb van, a játékok más betűkkel egészítik ki. "
                     + "A kétjegyű betűk (CS, SZ, ZS) a Betűkben és a Párosítóban szerepelnek, a többi játékban nem férnek el. A pipák megmaradnak.")
            }
        }
        .navigationTitle("Betűkészlet")
    }

    private func chip(_ text: String, on: Bool) -> some View {
        Button {
            var letters = LearnSettings.chosen(in: stored)
            if letters.remove(text) == nil { letters.insert(text) }
            stored = LearnSettings.stored(letters)
        } label: {
            Text(text)
                .font(.fredoka(26, .bold))
                .foregroundStyle(Cartoon.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? Cartoon.done : .white))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Cartoon.ink, lineWidth: on ? 3 : 1))
        }
        .buttonStyle(.plain) // each letter in the form row is its own button
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("letter-chip-\(text)")
    }
}
