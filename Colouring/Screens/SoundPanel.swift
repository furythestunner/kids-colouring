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
            VStack(spacing: 22) {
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
                        IconGlyph(symbol: "xmark", size: 50)
                            .frame(width: 72, height: 72)
                    }
                    .buttonStyle(CartoonButtonStyle(fill: Cartoon.back, radius: 24))
                    .accessibilityLabel("Bezár")
                    .accessibilityIdentifier("sound-close")
                }
                // Music volume on its own: the iPad's volume buttons make the effects quieter too (Balázs, 2026-12-29).
                MusicVolumeSlider(onMove: {
                    if musicMuted { musicMuted = false; Sound.setMusicMuted(false) }
                })
                .disabled(parentMusicOff)
                .opacity(parentMusicOff ? 0.4 : 1)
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
                IconGlyph(symbol: symbol, size: 84)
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

/// The music volume for the child: a thick track with a big knob, a small note on the left and a big one on the right.
/// It sets the same "music.volume" as the slider in the parent area. Moving it turns muted music back on.
struct MusicVolumeSlider: View {
    @AppStorage("music.volume") private var volume = 0.18
    var onMove: () -> Void = {}
    static let range = 0.05...0.6
    private let knob: CGFloat = 60

    var body: some View {
        HStack(spacing: 14) {
            IconGlyph(symbol: "music.note", size: 34)
            GeometryReader { geo in
                let width = max(geo.size.width - knob, 1)
                let part = CGFloat((volume - Self.range.lowerBound) / (Self.range.upperBound - Self.range.lowerBound))
                ZStack(alignment: .leading) {
                    Capsule().fill(Cartoon.muted)
                        .frame(height: 26)
                        .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
                    Capsule().fill(Cartoon.sound)
                        .frame(width: knob / 2 + width * part, height: 26)
                        .overlay(Capsule().strokeBorder(Cartoon.ink, lineWidth: 3))
                    Circle().fill(Color.white)
                        .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 4))
                        .frame(width: knob, height: knob)
                        .offset(x: width * part)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    let p = Double(min(max((drag.location.x - knob / 2) / width, 0), 1))
                    set(Self.range.lowerBound + p * (Self.range.upperBound - Self.range.lowerBound))
                })
            }
            .frame(width: 300, height: knob + 8)
            IconGlyph(symbol: "music.note", size: 58)
        }
        .accessibilityRepresentation {
            Slider(value: Binding(get: { volume }, set: { set($0) }), in: Self.range)
                .accessibilityLabel("Zene hangereje")
        }
        .accessibilityIdentifier("music-volume")
    }

    private func set(_ value: Double) {
        let v = min(max(value, Self.range.lowerBound), Self.range.upperBound)
        guard abs(v - volume) > 0.001 else { return }
        volume = v
        onMove()
        Music.settingsChanged()
    }
}

/// The panel the music button of the main menu opens: the music switch, the volume and a close button.
struct MusicPanel: View {
    @Binding var musicMuted: Bool
    let close: () -> Void

    var body: some View {
        ZStack {
            Cartoon.ink.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture { close() }
            HStack(spacing: 24) {
                Button {
                    musicMuted.toggle()
                    Sound.setMusicMuted(musicMuted)
                    Music.settingsChanged()
                    Sound.tap.play()
                } label: {
                    ZStack {
                        IconGlyph(symbol: "music.note", size: 70)
                        if musicMuted {
                            Capsule().fill(Cartoon.ink)
                                .frame(width: 7, height: 80)
                                .rotationEffect(.degrees(-45))
                        }
                    }
                    .frame(width: 100, height: 100)
                }
                .buttonStyle(CartoonButtonStyle(fill: musicMuted ? Cartoon.muted : Cartoon.sound, radius: 28))
                .accessibilityLabel("Zene")
                .accessibilityValue(musicMuted ? "ki" : "be")
                .accessibilityIdentifier("music-switch")
                MusicVolumeSlider(onMove: {
                    if musicMuted { musicMuted = false; Sound.setMusicMuted(false) }
                })
                Button { Sound.tap.play(); close() } label: {
                    IconGlyph(symbol: "xmark", size: 46)
                        .frame(width: 68, height: 68)
                }
                .buttonStyle(CartoonButtonStyle(fill: Cartoon.back, radius: 22))
                .accessibilityLabel("Bezár")
                .accessibilityIdentifier("music-close")
            }
            .padding(28)
            .cartoonPanel(radius: 32)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }
}
