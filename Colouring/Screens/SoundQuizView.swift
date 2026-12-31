import SwiftUI

/// One animal, vehicle or instrument for the Hangfelismerő sound game and finished colouring-sheet taps.
struct SoundQuizItem: Identifiable, Hashable {
    let id: String
    let assetName: String
    let sound: PackSound
    let hungarianName: String
    let keywords: [String]

    static let all: [SoundQuizItem] = [
        // Animals (quiz_* + existing pack sounds)
        SoundQuizItem(id: "dog", assetName: "obj_dog", sound: .quizDog, hungarianName: "kutya", keywords: ["kutya", "dog", "kutyus"]),
        SoundQuizItem(id: "cat", assetName: "obj_cat", sound: .meow, hungarianName: "cica", keywords: ["cica", "macska", "cat"]),
        SoundQuizItem(id: "cow", assetName: "obj_cow", sound: .cow, hungarianName: "tehén", keywords: ["tehen", "cow", "boci"]),
        SoundQuizItem(id: "horse", assetName: "obj_horse", sound: .quizHorse, hungarianName: "ló", keywords: ["lo", "horse", "paci"]),
        SoundQuizItem(id: "pig", assetName: "obj_pig", sound: .quizPig, hungarianName: "malac", keywords: ["malac", "diszno", "pig"]),
        SoundQuizItem(id: "sheep", assetName: "obj_sheep", sound: .quizSheep, hungarianName: "bárány", keywords: ["birka", "barany", "sheep"]),
        SoundQuizItem(id: "duck", assetName: "obj_duck", sound: .quizDuck, hungarianName: "kacsa", keywords: ["kacsa", "duck"]),
        SoundQuizItem(id: "hen", assetName: "obj_hen", sound: .hen, hungarianName: "tyúk", keywords: ["tyuk", "kakas", "hen", "rooster"]),
        SoundQuizItem(id: "chick", assetName: "obj_chick", sound: .chick, hungarianName: "csibe", keywords: ["csibe", "chick"]),
        SoundQuizItem(id: "bunny", assetName: "obj_bunny", sound: .bunny, hungarianName: "nyuszi", keywords: ["nyuszi", "nyul", "bunny", "rabbit"]),
        SoundQuizItem(id: "lion", assetName: "obj_lion", sound: .quizLion, hungarianName: "oroszlán", keywords: ["oroszlan", "lion"]),
        SoundQuizItem(id: "elephant", assetName: "obj_elephant", sound: .quizElephant, hungarianName: "elefánt", keywords: ["elefant", "elephant"]),
        SoundQuizItem(id: "owl", assetName: "obj_owl", sound: .quizOwl, hungarianName: "bagoly", keywords: ["bagoly", "owl"]),
        SoundQuizItem(id: "frog", assetName: "obj_frog", sound: .quizFrog, hungarianName: "béka", keywords: ["beka", "frog"]),
        SoundQuizItem(id: "wolf", assetName: "obj_wolf", sound: .quizWolf, hungarianName: "farkas", keywords: ["farkas", "wolf"]),
        SoundQuizItem(id: "dolphin", assetName: "obj_dolphin", sound: .quizDolphin, hungarianName: "delfin", keywords: ["delfin", "dolphin"]),
        SoundQuizItem(id: "bee", assetName: "obj_bee", sound: .quizBee, hungarianName: "méhecske", keywords: ["meh", "bee"]),
        // Vehicles
        SoundQuizItem(id: "car", assetName: "obj_car", sound: .quizCar, hungarianName: "autó", keywords: ["auto", "kocsi", "car"]),
        SoundQuizItem(id: "firetruck", assetName: "obj_firetruck", sound: .quizFiretruck, hungarianName: "tűzoltó", keywords: ["tuzolto", "fire"]),
        SoundQuizItem(id: "airplane", assetName: "obj_airplane", sound: .quizAirplane, hungarianName: "repülő", keywords: ["repulo", "plane"]),
        SoundQuizItem(id: "helicopter", assetName: "obj_helicopter", sound: .quizHelicopter, hungarianName: "helikopter", keywords: ["helikopter", "heli"]),
        SoundQuizItem(id: "motorbike", assetName: "obj_motorbike", sound: .quizMotorbike, hungarianName: "motor", keywords: ["motor"]),
        SoundQuizItem(id: "ship", assetName: "obj_ship", sound: .quizShip, hungarianName: "hajó", keywords: ["hajo", "vitorlas", "ship", "boat"]),
        SoundQuizItem(id: "train", assetName: "obj_train", sound: .whistle, hungarianName: "vonat", keywords: ["vonat", "train", "mozdony"]),
        // Instruments
        SoundQuizItem(id: "piano", assetName: "obj_piano", sound: .quizPiano, hungarianName: "zongora", keywords: ["zongora", "piano"]),
        SoundQuizItem(id: "guitar", assetName: "obj_guitar", sound: .quizGuitar, hungarianName: "gitár", keywords: ["gitar", "guitar"]),
        SoundQuizItem(id: "drum", assetName: "obj_drum", sound: .quizDrum, hungarianName: "dob", keywords: ["dob", "drum"]),
        SoundQuizItem(id: "flute", assetName: "obj_flute", sound: .quizFlute, hungarianName: "fuvola", keywords: ["fuvola", "flute"]),
        SoundQuizItem(id: "violin", assetName: "obj_violin", sound: .quizViolin, hungarianName: "hegedű", keywords: ["hegedu", "violin"]),
        SoundQuizItem(id: "xylophone", assetName: "obj_xylophone", sound: .quizXylophone, hungarianName: "xilofon", keywords: ["xilofon", "xylophone"]),
    ]

    /// Finds a matching animal, vehicle or instrument sound for a finished colouring sheet.
    static func sound(forSheetID sheetID: String) -> PackSound? {
        let folded = sheetID
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "hu_HU"))
        let parts = folded.split { !$0.isLetter }.map(String.init)
        return all.first { item in
            item.keywords.contains { kw in
                if kw.count <= 2 {
                    return parts.contains(kw)
                }
                return parts.contains { $0 == kw || $0.hasPrefix(kw) }
            }
        }?.sound
    }
}

/// Hangfelismerő: a sound plays, the child taps the matching picture from 3 or 4 big cards.
/// Wrong taps only wiggle gently (no score, no timer, no penalty). After 3 rounds, a celebration plays.
struct SoundQuizView: View {
    @EnvironmentObject private var router: Router
    @AppStorage("soundQuiz.level") private var level = 0

    private static let counts = [3, 4]
    private static let captions = ["3 kép", "4 kép"]
    private static let roundsPerParty = 3

    @State private var levelsOpen = false
    @State private var target: SoundQuizItem = SoundQuizItem.all[0]
    @State private var choices: [SoundQuizItem] = []
    @State private var roundDone = 0
    @State private var matchedID: String?
    @State private var wrongID: String?
    @State private var wrongToken = 0
    @State private var wiggle = false
    @State private var pulse = false
    @State private var party: Celebration?
    @State private var advanceToken = 0

    private var choiceCount: Int { Self.counts[min(max(level, 0), Self.counts.count - 1)] }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 24) {
                HStack(spacing: 20) {
                    LevelButton(id: "sound-quiz-level", level: level, captions: Self.captions, open: $levelsOpen)
                    Spacer()
                    RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                        .accessibilityIdentifier("back")
                }
                .frame(height: 90)

                Spacer(minLength: 0)

                playButton

                roundDots

                GeometryReader { geo in
                    choiceGrid(in: geo.size)
                }
                .frame(maxHeight: 320)

                Spacer(minLength: 0)
            }
            .padding(24)

            if let party {
                CelebrationOverlay(party: party) {
                    if self.party?.id == party.id {
                        self.party = nil
                        roundDone = 0
                        nextRound()
                    }
                }
                .id(party.id)
            }
        }
        .levelPanel(id: "sound-quiz-level", level: level, captions: Self.captions, open: $levelsOpen, pick: {
            level = $0
            if party == nil { nextRound() }
        }) { i in
            LevelArt.things(Self.counts[i])
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if choices.isEmpty { nextRound() }
        }
        .onDisappear {
            advanceToken += 1
        }
    }

    private var playButton: some View {
        Button { playTarget() } label: {
            Image("fn_sound")
                .resizable()
                .scaledToFit()
                .frame(width: 78, height: 78)
                .frame(width: 144, height: 144)
        }
        .buttonStyle(CartoonButtonStyle(fill: Cartoon.sound, radius: 72, edge: 8))
        .scaleEffect(pulse ? 1.1 : 1.0)
        .accessibilityLabel("Hang lejátszása")
        .accessibilityIdentifier("sound-quiz-play")
    }

    private var roundDots: some View {
        HStack(spacing: 16) {
            ForEach(0..<Self.roundsPerParty, id: \.self) { i in
                Circle()
                    .fill(i < roundDone ? Cartoon.done : Color.white)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().strokeBorder(Cartoon.ink, lineWidth: 3))
            }
        }
        .accessibilityHidden(true)
    }

    private func choiceGrid(in size: CGSize) -> some View {
        let count = max(choices.count, 1)
        let gap: CGFloat = 24
        let portrait = size.width < 680
        let cols = portrait ? 2 : count
        let rows = portrait ? (count + 1) / 2 : 1
        let card = max(110, min(240,
                                (size.width - gap * CGFloat(cols - 1)) / CGFloat(cols),
                                (size.height - 16 - gap * CGFloat(rows - 1)) / CGFloat(rows)))
        let columns = Array(repeating: GridItem(.fixed(card), spacing: gap), count: cols)
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(Array(choices.enumerated()), id: \.element.id) { index, item in
                choiceCard(item, index: index, size: card)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func choiceCard(_ item: SoundQuizItem, index: Int, size: CGFloat) -> some View {
        let isMatched = matchedID == item.id
        let isWrong = wrongID == item.id
        let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
        return Button { pick(item) } label: {
            Image(item.assetName)
                .resizable()
                .scaledToFit()
                .padding(size * 0.12)
                .frame(width: size, height: size)
                .background(
                    ZStack {
                        shape.fill(Cartoon.ink).offset(y: 7)
                        shape.fill(isMatched ? Cartoon.done : Color.white)
                        shape.strokeBorder(Cartoon.ink, lineWidth: 4)
                    }
                )
        }
        .buttonStyle(PressableStyle())
        .offset(x: isWrong ? (wiggle ? 10 : -10) : 0)
        .scaleEffect(isMatched ? 1.06 : 1.0)
        .accessibilityLabel(item.hungarianName)
        .accessibilityValue(item.id == target.id ? "target" : "other")
        .accessibilityIdentifier("sound-quiz-choice-\(index)")
    }

    private func playTarget() {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) { pulse = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            withAnimation(.easeOut(duration: 0.2)) { pulse = false }
        }
        if !target.sound.play() {
            Speech.say(target.hungarianName)
        }
    }

    private func pick(_ item: SoundQuizItem) {
        guard party == nil, matchedID == nil else { return }
        if item.id == target.id {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                matchedID = item.id
                roundDone += 1
            }
            Sound.twinkle.play()
            Speech.say(item.hungarianName)
            advanceToken += 1
            let token = advanceToken
            let done = roundDone
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
                guard advanceToken == token else { return }
                if done >= Self.roundsPerParty {
                    Sound.fanfare.play()
                    party = Celebration.random()
                    Speech.praise(interrupt: false)
                } else {
                    nextRound()
                }
            }
        } else {
            wrongToken += 1
            let token = wrongToken
            wrongID = item.id
            wiggle = false
            withAnimation(.easeInOut(duration: 0.08).repeatCount(6, autoreverses: true)) { wiggle = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                if wrongToken == token {
                    wrongID = nil
                    wiggle = false
                }
            }
        }
    }

    private func nextRound() {
        let pool = SoundQuizItem.all
        let previousID = target.id
        var next = pool.randomElement() ?? pool[0]
        if pool.count > 1 {
            while next.id == previousID {
                next = pool.randomElement() ?? pool[0]
            }
        }
        target = next
        var set: Set<SoundQuizItem> = [next]
        while set.count < min(choiceCount, pool.count) {
            if let other = pool.randomElement() {
                set.insert(other)
            }
        }
        choices = Array(set).shuffled()
        matchedID = nil
        wrongID = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            playTarget()
        }
    }
}
