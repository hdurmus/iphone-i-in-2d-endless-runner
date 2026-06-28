import SwiftUI
import UIKit

enum GameConstants {
    static let tubeCapacity = 4
}

enum BallColor: String, CaseIterable, Identifiable {
    case coral
    case sky
    case mint
    case lemon
    case violet
    case peach

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .coral: return Color(red: 0.98, green: 0.28, blue: 0.34)
        case .sky: return Color(red: 0.17, green: 0.63, blue: 0.96)
        case .mint: return Color(red: 0.20, green: 0.78, blue: 0.55)
        case .lemon: return Color(red: 1.00, green: 0.82, blue: 0.20)
        case .violet: return Color(red: 0.55, green: 0.36, blue: 0.95)
        case .peach: return Color(red: 1.00, green: 0.55, blue: 0.28)
        }
    }
}

struct Tube: Identifiable, Equatable {
    let id = UUID()
    var balls: [BallColor]

    var isComplete: Bool {
        guard balls.count == GameConstants.tubeCapacity, let first = balls.first else {
            return balls.isEmpty
        }
        return balls.allSatisfy { $0 == first }
    }
}

@MainActor
final class GameViewModel: ObservableObject {
    @Published private(set) var tubes: [Tube] = []
    @Published var selectedTubeID: UUID?
    @Published private(set) var moves = 0
    @Published private(set) var level = 1
    @Published private(set) var message = "Renkleri aynı tüplerde topla"

    private var history: [[Tube]] = []

    init() {
        startLevel(1)
    }

    func startLevel(_ newLevel: Int? = nil) {
        if let newLevel {
            level = max(1, newLevel)
        }
        let colorCount = min(4 + (level - 1) / 2, BallColor.allCases.count)
        let emptyTubeCount = level < 3 ? 2 : 3
        let colors = Array(BallColor.allCases.prefix(colorCount))
        var balls = colors.flatMap { Array(repeating: $0, count: GameConstants.tubeCapacity) }
        balls.shuffle()

        var generated = stride(from: 0, to: balls.count, by: GameConstants.tubeCapacity).map {
            Tube(balls: Array(balls[$0..<min($0 + GameConstants.tubeCapacity, balls.count)]))
        }
        generated.append(contentsOf: Array(repeating: Tube(balls: []), count: emptyTubeCount))

        tubes = generated
        history.removeAll()
        selectedTubeID = nil
        moves = 0
        message = "Renkleri aynı tüplerde topla"
    }

    func select(_ tube: Tube) {
        guard let targetIndex = tubes.firstIndex(where: { $0.id == tube.id }) else { return }

        if selectedTubeID == tube.id {
            selectedTubeID = nil
            return
        }

        guard let sourceID = selectedTubeID else {
            if !tubes[targetIndex].balls.isEmpty {
                selectedTubeID = tube.id
                message = "Şimdi uygun bir tüp seç"
                haptic(.light)
            }
            return
        }

        guard let sourceIndex = tubes.firstIndex(where: { $0.id == sourceID }) else {
            selectedTubeID = nil
            return
        }

        move(from: sourceIndex, to: targetIndex)
    }

    func undo() {
        guard let previous = history.popLast() else { return }
        tubes = previous
        moves = max(0, moves - 1)
        selectedTubeID = nil
        message = "Hamle geri alındı"
        haptic(.soft)
    }

    func restart() {
        startLevel(level)
        haptic(.medium)
    }

    func nextLevel() {
        startLevel(level + 1)
        haptic(.heavy)
    }

    private func move(from sourceIndex: Int, to targetIndex: Int) {
        defer { selectedTubeID = nil }
        guard sourceIndex != targetIndex else { return }
        guard let movingColor = tubes[sourceIndex].balls.last else { return }
        guard tubes[targetIndex].balls.count < GameConstants.tubeCapacity else {
            message = "Bu tüp dolu"
            haptic(.rigid)
            return
        }
        if let targetColor = tubes[targetIndex].balls.last, targetColor != movingColor {
            message = "Sadece aynı rengin üstüne koyabilirsin"
            haptic(.rigid)
            return
        }

        history.append(tubes)
        tubes[sourceIndex].balls.removeLast()
        tubes[targetIndex].balls.append(movingColor)
        moves += 1
        message = isSolved ? "Harika! Sonraki bölüm hazır" : "Güzel hamle"
        haptic(isSolved ? .heavy : .light)
    }

    private var isSolved: Bool {
        tubes.allSatisfy { $0.isComplete }
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

struct ContentView: View {
    @StateObject private var game = GameViewModel()

    var body: some View {
        ZStack {
            PremiumBackground()

            VStack(spacing: 18) {
                header
                gameBoard
                controls
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 18)
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sort Studio")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .shadow(color: .cyan.opacity(0.32), radius: 14, y: 6)
                    Text(game.message)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.72))
                }
                Spacer()
                VStack(spacing: 4) {
                    Text("Bölüm")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                    Text("\(game.level)")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                }
                .frame(width: 78, height: 68)
                .background(
                    LinearGradient(
                        colors: [.white.opacity(0.22), .white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.white.opacity(0.20), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.28), radius: 16, y: 10)
            }

            HStack(spacing: 10) {
                StatPill(title: "Hamle", value: "\(game.moves)")
                StatPill(title: "Tüp", value: "\(game.tubes.count)")
            }
        }
        .foregroundStyle(.white)
    }

    private var gameBoard: some View {
        GeometryReader { proxy in
            let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: proxy.size.width > 390 ? 4 : 3)

            ZStack(alignment: .bottom) {
                BoardSurface()
                    .padding(.horizontal, 4)
                    .padding(.bottom, 10)

                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 22) {
                        ForEach(game.tubes) { tube in
                            TubeView(
                                tube: tube,
                                isSelected: game.selectedTubeID == tube.id,
                                capacity: GameConstants.tubeCapacity
                            )
                            .onTapGesture {
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.76)) {
                                    game.select(tube)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Button(action: game.undo) {
                Label("Geri", systemImage: "arrow.uturn.backward")
            }
            Button(action: game.restart) {
                Label("Yenile", systemImage: "arrow.clockwise")
            }
            Button(action: game.nextLevel) {
                Label("Sonraki", systemImage: "chevron.right.circle.fill")
            }
        }
        .buttonStyle(ControlButtonStyle())
    }
}

struct PremiumBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.02, green: 0.04, blue: 0.10),
                    Color(red: 0.05, green: 0.11, blue: 0.22),
                    Color(red: 0.01, green: 0.03, blue: 0.07)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [.cyan.opacity(0.34), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 330
            )

            RadialGradient(
                colors: [.purple.opacity(0.24), .clear],
                center: .bottomLeading,
                startRadius: 30,
                endRadius: 360
            )

            VStack {
                Spacer()
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.10), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 260)
                    .rotation3DEffect(.degrees(62), axis: (x: 1, y: 0, z: 0), perspective: 0.65)
                    .blur(radius: 1)
            }
        }
        .ignoresSafeArea()
    }
}

struct BoardSurface: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22)
            .fill(
                LinearGradient(
                    colors: [.white.opacity(0.14), .white.opacity(0.035)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(.white.opacity(0.16), lineWidth: 1)
            )
            .frame(height: 92)
            .shadow(color: .cyan.opacity(0.18), radius: 30, y: 6)
            .shadow(color: .black.opacity(0.45), radius: 26, y: 18)
            .rotation3DEffect(.degrees(58), axis: (x: 1, y: 0, z: 0), perspective: 0.72)
    }
}

struct TubeView: View {
    let tube: Tube
    let isSelected: Bool
    let capacity: Int

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                tubeBackGlow
                tubeShape
                VStack(spacing: 7) {
                    ForEach(Array(tube.balls.enumerated()), id: \.offset) { _, ball in
                        BallView(ball: ball)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.bottom, 10)
            }
            .frame(width: 74, height: 204)
            .offset(y: isSelected ? -12 : 0)
            .rotation3DEffect(.degrees(isSelected ? -10 : -6), axis: (x: 1, y: 0, z: 0), perspective: 0.62)
            .rotation3DEffect(.degrees(isSelected ? 4 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.62)
            .shadow(color: isSelected ? .cyan.opacity(0.48) : .black.opacity(0.34), radius: isSelected ? 22 : 12, y: 12)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Tüp, \(tube.balls.count) top")
    }

    private var tubeBackGlow: some View {
        Capsule()
            .fill(isSelected ? Color.cyan.opacity(0.22) : Color.white.opacity(0.05))
            .frame(width: 84, height: 182)
            .blur(radius: isSelected ? 14 : 9)
            .offset(y: 8)
    }

    private var tubeShape: some View {
        RoundedRectangle(cornerRadius: 24)
            .fill(
                LinearGradient(
                    colors: [
                        .white.opacity(0.24),
                        .white.opacity(0.07),
                        .white.opacity(0.03)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(alignment: .top) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.68), .white.opacity(0.16)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 72, height: 16)
                    .offset(y: -5)
                    .shadow(color: .white.opacity(0.18), radius: 7, y: 2)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .stroke(
                        LinearGradient(
                            colors: [
                                isSelected ? .cyan.opacity(0.95) : .white.opacity(0.58),
                                .white.opacity(0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isSelected ? 3 : 1.5
                    )
            }
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.30))
                    .frame(width: 8)
                    .padding(.vertical, 24)
                    .padding(.leading, 12)
                    .blur(radius: 0.5)
            }
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(.black.opacity(0.22))
                    .frame(height: 22)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
            }
    }
}

struct BallView: View {
    let ball: BallColor

    var body: some View {
        ZStack(alignment: .topLeading) {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            .white.opacity(0.98),
                            ball.color.opacity(0.96),
                            ball.color.opacity(0.70),
                            .black.opacity(0.28)
                        ],
                        center: UnitPoint(x: 0.28, y: 0.22),
                        startRadius: 2,
                        endRadius: 34
                    )
                )

            Circle()
                .fill(.white.opacity(0.78))
                .frame(width: 14, height: 14)
                .offset(x: 12, y: 10)
                .blur(radius: 1)

            Circle()
                .stroke(.white.opacity(0.42), lineWidth: 1.5)
        }
        .frame(width: 52, height: 52)
        .shadow(color: ball.color.opacity(0.45), radius: 12, y: 5)
        .shadow(color: .black.opacity(0.22), radius: 5, y: 4)
        .rotation3DEffect(.degrees(10), axis: (x: 1, y: -0.3, z: 0), perspective: 0.6)
    }
}

struct StatPill: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.64))
            Spacer()
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(
            LinearGradient(
                colors: [.white.opacity(0.18), .white.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.20), radius: 12, y: 8)
    }
}

struct ControlButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                LinearGradient(
                    colors: configuration.isPressed
                        ? [.cyan.opacity(0.32), .white.opacity(0.10)]
                        : [.white.opacity(0.17), .white.opacity(0.07)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: .black.opacity(configuration.isPressed ? 0.14 : 0.28), radius: 14, y: configuration.isPressed ? 4 : 9)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
