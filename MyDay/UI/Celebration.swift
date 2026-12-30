import SwiftUI

/// Короткий залп конфетти. При включённом «Уменьшении движения» не показывается.
struct ConfettiView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let trigger: Int
    @State private var start: Date?
    @State private var pieces: [Piece] = []

    private static let duration: TimeInterval = 2.4

    private struct Piece {
        let x = Double.random(in: 0.1...0.9)
        let drift = Double.random(in: -0.25...0.25)
        let lift = Double.random(in: 0.35...0.85)
        let spin = Double.random(in: -9...9)
        let size = Double.random(in: 7...12)
        let color = [Color.brand, .flame, Color(light: 0xF2A600, dark: 0xFFC24B), HabitTint.indigo.color, HabitTint.blue.color]
            .randomElement() ?? .brand
    }

    var body: some View {
        ZStack {
            if let start {
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        draw(in: context, size: size, progress: timeline.date.timeIntervalSince(start) / Self.duration)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: trigger) {
            guard trigger > 0, !reduceMotion else { return }
            pieces = (0..<70).map { _ in Piece() }
            start = Date()
            try? await Task.sleep(for: .seconds(Self.duration))
            if !Task.isCancelled { start = nil }
        }
    }

    private func draw(in context: GraphicsContext, size: CGSize, progress: Double) {
        guard progress >= 0, progress < 1 else { return }
        for piece in pieces {
            // Взлёт снизу и падение по параболе.
            let height = 4 * piece.lift * progress * (1 - progress) * 1.1
            let x = (piece.x + piece.drift * progress) * size.width
            let y = size.height * (1.02 - height)
            var layer = context
            layer.opacity = progress > 0.8 ? (1 - progress) * 5 : 1
            layer.translateBy(x: x, y: y)
            layer.rotate(by: .radians(piece.spin * progress))
            let rect = CGRect(x: -piece.size / 2, y: -piece.size / 3, width: piece.size, height: piece.size * 0.66)
            layer.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(piece.color))
        }
    }
}

/// Карточка с новыми значками или уровнем.
struct CelebrationCard: View {
    let celebration: Celebration
    let close: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture(perform: close)

            VStack(spacing: 20) {
                if let level = celebration.level {
                    row(symbol: "arrow.up.circle.fill", title: "Уровень \(level.number)", detail: level.title)
                }
                ForEach(celebration.badges) { badge in
                    row(symbol: badge.symbol, title: badge.title, detail: badge.detail)
                }
                Button(action: close) {
                    Text("Здорово")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier("celebration-close")
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(Color.card, in: .rect(cornerRadius: 32))
            .padding(24)
        }
        .accessibilityAddTraits(.isModal)
    }

    private func row(symbol: String, title: String, detail: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.onTint)
                .frame(width: 84, height: 84)
                .background(Color.brand, in: .circle)
            Text(title)
                .font(.title2.bold())
            Text(detail)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
}
