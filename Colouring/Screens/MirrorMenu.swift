import SwiftUI

/// The mirror drawing menu (home, drawing group): three cards, X2, X4 and X6.
/// Each card opens white paper with that mirror already on; the mirror button still switches it (#27).
struct MirrorMenuView: View {
    @EnvironmentObject private var router: Router

    private static let folds = [2, 4, 6]
    private let columns = [GridItem(.adaptive(minimum: 260), spacing: 36)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 36) {
                ForEach(Self.folds, id: \.self) { fold in
                    FolderCard(title: "×\(fold)", tint: Color(rgb: 0xDFD0FF), id: "mirror-\(fold)", action: {
                        router.go(.colouring(.new(themeID: BlankPaper.themeID, sheetID: "white", mode: .free,
                                                  mirror: fold)))
                    }) {
                        MirrorPreview(fold: fold)
                            .padding(.horizontal, 14)
                            .padding(.top, 10)
                            .padding(.bottom, 26)
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 116) // clear of the Back button and its edge
            .padding(.bottom, 40)
        }
        .background(AppBackground())
        .overlay(alignment: .topTrailing) {
            RoundIconButton(symbol: "chevron.backward", fill: Cartoon.back, label: "Vissza") { router.tapBack() }
                .accessibilityIdentifier("back")
                .padding(.horizontal, 28)
                .padding(.top, 20)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// An example of mirror drawing: a few strokes in one part, copied the same way the canvas copies them,
/// with the dashed mirror lines. Drawn in code (own art).
struct MirrorPreview: View {
    let fold: Int

    private static let strokes: [(Color, [CGPoint])] = [
        // A curl and a leaf in the top left part, a dot near the middle (as a share of the picture).
        (Color(red: 0.96, green: 0.42, blue: 0.62),
         [CGPoint(x: 0.10, y: 0.18), CGPoint(x: 0.30, y: 0.02), CGPoint(x: 0.44, y: 0.30), CGPoint(x: 0.30, y: 0.40)]),
        (Color(red: 0.25, green: 0.60, blue: 0.95),
         [CGPoint(x: 0.16, y: 0.46), CGPoint(x: 0.24, y: 0.30), CGPoint(x: 0.40, y: 0.36), CGPoint(x: 0.42, y: 0.46)]),
        (Color(red: 0.26, green: 0.70, blue: 0.36),
         [CGPoint(x: 0.34, y: 0.12), CGPoint(x: 0.40, y: 0.06), CGPoint(x: 0.46, y: 0.12), CGPoint(x: 0.44, y: 0.22)]),
    ]

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            // White paper.
            let paper = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: s * 0.06)
            ctx.fill(paper, with: .color(.white))
            ctx.clip(to: paper)

            // Dashed mirror lines, as on the canvas.
            let reach = hypot(size.width, size.height)
            var lines = Path()
            for a in CanvasView.mirrorLineAngles(fold) {
                lines.move(to: CGPoint(x: c.x - cos(a) * reach, y: c.y - sin(a) * reach))
                lines.addLine(to: CGPoint(x: c.x + cos(a) * reach, y: c.y + sin(a) * reach))
            }
            ctx.stroke(lines, with: .color(Color.purple.opacity(0.35)),
                       style: StrokeStyle(lineWidth: max(2, s * 0.025), dash: [s * 0.08, s * 0.06]))

            // The strokes in their own part, then every copy. In X4 and X6 they sit nearer the middle.
            let pull: CGFloat = fold == 2 ? 1 : 0.85
            let transforms = [CGAffineTransform.identity] + CanvasView.mirrorCopies(fold, center: c)
            for (colour, p) in Self.strokes {
                let q = p.map {
                    CGPoint(x: c.x + ($0.x * size.width - c.x) * pull, y: c.y + ($0.y * size.height - c.y) * pull)
                }
                var path = Path()
                path.move(to: q[0])
                path.addCurve(to: q[3], control1: q[1], control2: q[2])
                for t in transforms {
                    ctx.stroke(path.applying(t), with: .color(colour),
                               style: StrokeStyle(lineWidth: s * 0.06, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
