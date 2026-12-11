import SwiftUI
import UIKit

enum DoodlePalette {
    static let colors: [Color] = [
        AppTheme.coral,
        AppTheme.ink,
        AppTheme.sage,
        AppTheme.sky,
        AppTheme.butter
    ]

    static func color(for index: Int) -> Color {
        guard !colors.isEmpty else { return AppTheme.coral }
        let safeIndex = ((index % colors.count) + colors.count) % colors.count
        return colors[safeIndex]
    }
}

enum DoodleDrawing {
    static func path(for points: [DoodlePoint], size: CGSize) -> Path {
        var path = Path()
        guard let first = points.first, size.width > 0, size.height > 0 else {
            return path
        }

        let start = CGPoint(
            x: first.x * size.width,
            y: first.y * size.height
        )
        path.move(to: start)

        for point in points.dropFirst() {
            path.addLine(to: CGPoint(
                x: point.x * size.width,
                y: point.y * size.height
            ))
        }
        return path
    }

    static func draw(
        _ strokes: [DoodleStroke],
        in context: inout GraphicsContext,
        size: CGSize,
        lineWidth: CGFloat = 3.2
    ) {
        for stroke in strokes {
            let color = DoodlePalette.color(for: stroke.colorIndex)
            if stroke.points.count == 1, let point = stroke.points.first {
                let center = CGPoint(
                    x: point.x * size.width,
                    y: point.y * size.height
                )
                let dot = Path(
                    ellipseIn: CGRect(
                        x: center.x - lineWidth / 2,
                        y: center.y - lineWidth / 2,
                        width: lineWidth,
                        height: lineWidth
                    )
                )
                context.fill(dot, with: .color(color))
            } else {
                context.stroke(
                    path(for: stroke.points, size: size),
                    with: .color(color),
                    style: StrokeStyle(
                        lineWidth: lineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
            }
        }
    }
}

struct DoodleCanvasView: View {
    @Binding var strokes: [DoodleStroke]
    let colorIndex: Int

    @State private var currentPoints: [DoodlePoint] = []

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                paper

                Canvas { context, canvasSize in
                    DoodleDrawing.draw(strokes, in: &context, size: canvasSize)

                    if !currentPoints.isEmpty {
                        let live = DoodleStroke(
                            colorIndex: colorIndex,
                            points: currentPoints
                        )
                        DoodleDrawing.draw(
                            [live],
                            in: &context,
                            size: canvasSize,
                            lineWidth: 3.6
                        )
                    }
                }

                if strokes.isEmpty && currentPoints.isEmpty {
                    VStack(spacing: 7) {
                        Image(systemName: "scribble.variable")
                            .font(.system(size: 24, weight: .light))
                        Text("在这里乱画")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(AppTheme.tertiaryInk)
                    .allowsHitTesting(false)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let point = DoodlePoint.normalized(
                            value.location,
                            in: size
                        )
                        if let last = currentPoints.last {
                            let dx = point.x - last.x
                            let dy = point.y - last.y
                            guard dx * dx + dy * dy > 0.00002 else { return }
                        }
                        currentPoints.append(point)
                    }
                    .onEnded { _ in
                        guard !currentPoints.isEmpty else { return }
                        strokes.append(
                            DoodleStroke(
                                colorIndex: colorIndex,
                                points: currentPoints
                            )
                        )
                        currentPoints = []
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    }
            )
            .accessibilityLabel("涂鸦画板")
            .accessibilityHint("用手指在画板里涂鸦")
        }
        .frame(height: 220)
    }

    private var paper: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)

            Canvas { context, canvasSize in
                var grid = Path()
                let gap: CGFloat = 26
                var x: CGFloat = gap
                while x < canvasSize.width {
                    grid.move(to: CGPoint(x: x, y: 0))
                    grid.addLine(to: CGPoint(x: x, y: canvasSize.height))
                    x += gap
                }
                var y: CGFloat = gap
                while y < canvasSize.height {
                    grid.move(to: CGPoint(x: 0, y: y))
                    grid.addLine(to: CGPoint(x: canvasSize.width, y: y))
                    y += gap
                }
                context.stroke(
                    grid,
                    with: .color(AppTheme.peach.opacity(0.22)),
                    lineWidth: 0.7
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    AppTheme.coral.opacity(0.22),
                    style: StrokeStyle(lineWidth: 1.2, dash: [5, 5])
                )
        }
    }
}

struct DoodleThumbnail: View {
    let strokes: [DoodleStroke]

    var body: some View {
        Canvas { context, size in
            DoodleDrawing.draw(
                strokes,
                in: &context,
                size: size,
                lineWidth: 1.8
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(AppTheme.peachSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(AppTheme.coral.opacity(0.20), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
