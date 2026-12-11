import Combine
import SwiftUI
import UIKit

struct WorkoutSessionView: View {
    @Environment(\.dismiss) private var dismiss

    let plan: WorkoutPlan
    let onFinish: (Int) -> Void

    @State private var blockIndex = 0
    @State private var remaining: Int
    @State private var isPaused = false
    @State private var isFinished = false
    @State private var didSave = false
    @State private var showExitConfirm = false
    @State private var startedAt = Date()

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(plan: WorkoutPlan, onFinish: @escaping (Int) -> Void) {
        self.plan = plan
        self.onFinish = onFinish
        _remaining = State(
            initialValue: Self.seconds(for: plan.blocks.first, fast: Self.isFast)
        )
    }

    private var currentBlock: WorkoutBlock {
        plan.blocks[min(blockIndex, plan.blocks.count - 1)]
    }

    private var nextBlock: WorkoutBlock? {
        guard blockIndex + 1 < plan.blocks.count else { return nil }
        return plan.blocks[blockIndex + 1]
    }

    private var blockProgress: Double {
        let total = Double(blockSeconds(for: currentBlock))
        guard total > 0 else { return 0 }
        return min(1, max(0, 1 - Double(remaining) / total))
    }

    private var timeText: String {
        String(format: "%02d:%02d", remaining / 60, remaining % 60)
    }

    var body: some View {
        ZStack {
            AppBackground()

            if isFinished {
                finishedView
            } else {
                sessionBody
            }
        }
        .alert("要提前结束吗？", isPresented: $showExitConfirm) {
            Button("继续练", role: .cancel) {}
            Button("结束练习", role: .destructive) {
                dismiss()
            }
        } message: {
            Text("这次不会记录，随时可以重新开始。")
        }
        .onReceive(timer) { _ in
            tick()
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    // MARK: - 跟练中

    private var sessionBody: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    timerRing
                    currentInfo
                    nextUpCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }

            controls
        }
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    closeTapped()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .frame(width: 34, height: 34)
                        .background(AppTheme.surface)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(AppTheme.stroke, lineWidth: 1))
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("关闭跟练")

                Spacer()

                VStack(spacing: 1) {
                    Text("跟练中")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.6)
                        .foregroundStyle(AppTheme.tertiaryInk)
                    Text("第 \(blockIndex + 1) / \(plan.blocks.count) 节")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                }

                Spacer()

                Button {
                    showExitConfirm = true
                } label: {
                    Text("结束")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)

            HStack(spacing: 6) {
                ForEach(Array(plan.blocks.enumerated()), id: \.element.id) { index, _ in
                    Capsule()
                        .fill(segmentColor(at: index))
                        .frame(height: 5)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .fill(plan.background.opacity(0.5))
                .frame(width: 250, height: 250)
                .blur(radius: 18)

            ProgressRing(
                progress: blockProgress,
                lineWidth: 10,
                tint: plan.tint,
                track: plan.background
            )
            .frame(width: 226, height: 226)

            VStack(spacing: 10) {
                Image(systemName: currentBlock.symbol)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(plan.tint)

                Text(timeText)
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.ink)
                    .contentTransition(.numericText(countsDown: true))

                Text(currentBlock.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                if isPaused {
                    Text("已暂停")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                }
            }
        }
    }

    private var currentInfo: some View {
        VStack(spacing: 7) {
            Text(currentBlock.detail)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text("第 \(blockIndex + 1) 节 · \(currentBlock.minutes) 分钟")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.tertiaryInk)
        }
        .frame(maxWidth: .infinity)
    }

    private var nextUpCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(plan.background)
                Image(systemName: nextBlock?.symbol ?? "checkmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(plan.tint)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(nextBlock == nil ? "最后一节啦" : "接下来")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(AppTheme.tertiaryInk)
                Text(nextBlock?.title ?? "完成这一节就结束")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
            }

            Spacer(minLength: 4)

            if let nextBlock {
                Text("\(nextBlock.minutes) 分钟")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(AppTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
    }

    private var controls: some View {
        VStack(spacing: 10) {
            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                withAnimation(.easeOut(duration: 0.18)) {
                    isPaused.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                    Text(isPaused ? "继续" : "暂停一下")
                }
            }
            .buttonStyle(PrimaryButtonStyle(tint: plan.tint))
            .accessibilityLabel(isPaused ? "继续跟练" : "暂停跟练")

            HStack(spacing: 18) {
                Button {
                    skipBlock()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("跳过这一节")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(AppTheme.secondaryInk)
                }
                .buttonStyle(.plain)

                Text("·")
                    .foregroundStyle(AppTheme.tertiaryInk)

                Button {
                    showExitConfirm = true
                } label: {
                    Text("提前结束")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 2)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(
            LinearGradient(
                colors: [
                    AppTheme.background.opacity(0),
                    AppTheme.background,
                    AppTheme.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    // MARK: - 完成

    private var finishedView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 24)

            ZStack {
                Circle()
                    .fill(plan.background)
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(plan.tint)
            }

            Text("完成啦")
                .font(.system(size: 29, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            Text("\(plan.title) · \(plan.minutes) 分钟")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .multilineTextAlignment(.center)

            Text("今天又照顾了自己一次，去喝口水吧。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppTheme.tertiaryInk)

            HStack(spacing: 8) {
                PillLabel(
                    text: plan.placeLabel,
                    icon: plan.isOutdoor ? "sun.max.fill" : "house.fill",
                    tint: plan.tint,
                    background: plan.background
                )
                PillLabel(
                    text: "\(plan.blocks.count) 节",
                    icon: "list.bullet",
                    tint: AppTheme.coralDeep,
                    background: AppTheme.peachSoft
                )
                PillLabel(
                    text: plan.intensity,
                    icon: "speedometer",
                    tint: AppTheme.sky,
                    background: AppTheme.skySoft
                )
            }
            .padding(.top, 2)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                Button {
                    saveAndClose()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: didSave ? "checkmark.circle.fill" : "checkmark")
                        Text(didSave ? "已经记下啦" : "完成打卡")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(tint: plan.tint))
                .disabled(didSave)

                Button {
                    reset()
                } label: {
                    Text("再练一次")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 2)
                }
                .buttonStyle(.plain)

                Button {
                    dismiss()
                } label: {
                    Text("先回运动页")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 14)
        }
        .padding(.horizontal, 28)
    }

    // MARK: - 计时

    private func tick() {
        guard !isPaused, !isFinished, !plan.blocks.isEmpty else { return }

        if remaining > 1 {
            remaining -= 1
        } else {
            advance()
        }
    }

    private func advance() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        if blockIndex + 1 < plan.blocks.count {
            blockIndex += 1
            remaining = blockSeconds(for: plan.blocks[blockIndex])
        } else {
            withAnimation(.easeInOut(duration: 0.3)) {
                isFinished = true
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private func skipBlock() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        advance()
    }

    private func closeTapped() {
        if isFinished || Date().timeIntervalSince(startedAt) < 5 {
            dismiss()
            return
        }
        showExitConfirm = true
    }

    private func saveAndClose() {
        guard !didSave else { return }
        didSave = true
        onFinish(plan.minutes)
    }

    private func reset() {
        blockIndex = 0
        remaining = blockSeconds(for: plan.blocks[0])
        isPaused = false
        isFinished = false
        didSave = false
        startedAt = Date()
    }

    private func blockSeconds(for block: WorkoutBlock) -> Int {
        Self.seconds(for: block, fast: Self.isFast)
    }

    private func segmentColor(at index: Int) -> Color {
        if index < blockIndex { return plan.tint }
        if index == blockIndex { return plan.tint.opacity(0.45) }
        return plan.background
    }

    private static var isFast: Bool {
        ProcessInfo.processInfo.arguments.contains("--workout-fast")
    }

    private static func seconds(for block: WorkoutBlock?, fast: Bool) -> Int {
        guard let block else { return 1 }
        return fast ? 2 : block.seconds
    }
}
