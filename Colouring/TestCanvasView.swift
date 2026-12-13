import SwiftUI

/// Step 1 test screen: proves that the cloud build and the AltStore install work.
/// A simple finger-drawing canvas with a few colours, undo and clear.
struct Stroke {
    var points: [CGPoint]
    var color: Color
    var width: CGFloat
}

struct TestCanvasView: View {
    @State private var strokes: [Stroke] = []
    @State private var current: Stroke?
    @State private var color: Color = .red

    private let palette: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink, .brown, .black]

    private var buildLabel: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.white.ignoresSafeArea()

            Canvas { context, _ in
                for stroke in strokes + (current.map { [$0] } ?? []) {
                    context.stroke(path(for: stroke),
                                   with: .color(stroke.color),
                                   style: StrokeStyle(lineWidth: stroke.width, lineCap: .round, lineJoin: .round))
                }
            }
            .ignoresSafeArea()
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if current == nil {
                            current = Stroke(points: [value.location], color: color, width: 18)
                        } else {
                            current?.points.append(value.location)
                        }
                    }
                    .onEnded { _ in
                        if let finished = current { strokes.append(finished) }
                        current = nil
                    }
            )

            toolbar
        }
        .overlay(alignment: .topTrailing) {
            Text(buildLabel)
                .font(.caption2)
                .foregroundStyle(.gray.opacity(0.6))
                .padding(8)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            Button { if !strokes.isEmpty { strokes.removeLast() } } label: {
                Image(systemName: "arrow.uturn.backward.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.gray)
            }
            ForEach(palette.indices, id: \.self) { i in
                let swatch = palette[i]
                Circle()
                    .fill(swatch)
                    .frame(width: 60, height: 60)
                    .overlay(Circle().stroke(Color.white, lineWidth: 4))
                    .shadow(radius: swatch == color ? 6 : 1)
                    .scaleEffect(swatch == color ? 1.15 : 1.0)
                    .onTapGesture { color = swatch }
            }
            Button { strokes.removeAll() } label: {
                Image(systemName: "trash.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.gray)
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.bottom, 20)
    }

    private func path(for stroke: Stroke) -> Path {
        var path = Path()
        guard let first = stroke.points.first else { return path }
        path.move(to: first)
        if stroke.points.count == 1 {
            path.addLine(to: first)
        } else {
            for point in stroke.points.dropFirst() { path.addLine(to: point) }
        }
        return path
    }
}
