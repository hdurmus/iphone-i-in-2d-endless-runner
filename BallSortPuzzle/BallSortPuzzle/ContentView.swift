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
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.09, blue: 0.18),
                    Color(red: 0.08, green: 0.15, blue: 0.28),
                    Color(red: 0.03, green: 0.07, blue: 0.13)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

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
                    Text("Ball Sort")
                        .font(.system(size: 34, weight: .black, design: .rounded))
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
                .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.white.opacity(0.14), lineWidth: 1)
                )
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
            let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: proxy.size.width > 390 ? 4 : 3)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(game.tubes) { tube in
                        TubeView(
                            tube: tube,
                            isSelected: game.selectedTubeID == tube.id,
                            capacity: GameConstants.tubeCapacity
                        )
                        .onTapGesture {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                game.select(tube)
                            }
                        }
                    }
                }
                .padding(.vertical, 12)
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

struct TubeView: View {
    let tube: Tube
    let isSelected: Bool
    let capacity: Int

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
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
            .shadow(color: isSelected ? .cyan.opacity(0.4) : .black.opacity(0.26), radius: isSelected ? 18 : 8, y: 8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Tüp, \(tube.balls.count) top")
    }

    private var tubeShape: some View {
        RoundedRectangle(cornerRadius: 24)
            .fill(.white.opacity(0.08))
            .overlay(alignment: .top) {
                Capsule()
                    .fill(.white.opacity(0.18))
                    .frame(width: 68, height: 14)
                    .offset(y: -5)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .stroke(isSelected ? Color.cyan : .white.opacity(0.26), lineWidth: isSelected ? 3 : 2)
            }
            .overlay(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 18)
                    .fill(.white.opacity(0.08))
                    .frame(height: 22)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
            }
    }
}

struct BallView: View {
    let ball: BallColor

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [.white.opacity(0.85), ball.color, ball.color.opacity(0.72)],
                    center: .topLeading,
                    startRadius: 3,
                    endRadius: 32
                )
            )
            .frame(width: 50, height: 50)
            .overlay(
                Circle()
                    .stroke(.white.opacity(0.38), lineWidth: 2)
            )
            .shadow(color: ball.color.opacity(0.35), radius: 10, y: 5)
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
        .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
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
            .background(configuration.isPressed ? Color.cyan.opacity(0.22) : Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.white.opacity(0.14), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
