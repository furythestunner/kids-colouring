import SwiftUI

/// The small panel the Hang button opens on the drawing screen: two big switches, icons only.
/// Music (the background songs) and effects (button sounds and the drawing voice) each mute on their own.
struct SoundPanel: View {
    @Binding var musicMuted: Bool
    @Binding var effectsMuted: Bool
    let close: () -> Void

    private var parentMusicOff: Bool { !(UserDefaults.standard.object(forKey: "music.on") as? Bool ?? true) }
    private var parentSoundOff: Bool { !(UserDefaults.standard.object(forKey: "sound.on") as? Bool ?? true) }

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { close() }
            HStack(spacing: 28) {
                switchTile(symbol: "music.note", muted: musicMuted || parentMusicOff, id: "sound-music") {
                    musicMuted.toggle()
                    Sound.setMusicMuted(musicMuted)
                    Music.settingsChanged()
                    Sound.tap.play()
                }
                .disabled(parentMusicOff)
                switchTile(symbol: (effectsMuted || parentSoundOff) ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           muted: effectsMuted || parentSoundOff, id: "sound-effects", slash: false) {
                    effectsMuted.toggle()
                    Sound.setEffectsMuted(effectsMuted)
                    if effectsMuted { Speech.stop() }
                    Sound.tap.play() // silent when muted
                }
                .disabled(parentSoundOff)
                Button { Sound.tap.play(); close() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(Cartoon.ink)
                        .frame(width: 72, height: 72)
                }
                .buttonStyle(CartoonButtonStyle(fill: Cartoon.back, radius: 24))
                .accessibilityLabel("Bezár")
                .accessibilityIdentifier("sound-close")
            }
            .padding(32)
            .cartoonPanel(radius: 34)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }

    /// One big switch tile: orange when on, grey with a slash when muted.
    private func switchTile(symbol: String, muted: Bool, id: String, slash: Bool = true,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Image(systemName: symbol)
                    .font(.system(size: 52, weight: .heavy))
                    .foregroundStyle(Cartoon.ink)
                if muted && slash {
                    Capsule().fill(Cartoon.ink)
                        .frame(width: 8, height: 92)
                        .rotationEffect(.degrees(-45))
                }
            }
            .frame(width: 120, height: 120)
        }
        .buttonStyle(CartoonButtonStyle(fill: muted ? Cartoon.muted : Cartoon.sound, radius: 30))
        .accessibilityLabel(id == "sound-music" ? "Zene" : "Hangok")
        .accessibilityValue(muted ? "ki" : "be")
        .accessibilityIdentifier(id)
    }
}
