import SwiftUI
import UIKit

struct LearnSessionView: View {
    enum SessionMode {
        case learn
        case review
        case extra
    }

    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: LearningStore

    @State private var mode: SessionMode
    @State private var cards: [LearnSessionCard]
    @State private var isRevealed = false
    @State private var didAnswer = false
    @State private var reviewRequeued: Set<String> = []
    @State private var toast: String?
    @State private var showExitConfirm = false

    init(store: LearningStore, mode: SessionMode) {
        self.store = store
        _mode = State(initialValue: mode)
        _cards = State(
            initialValue: {
                switch mode {
                case .review:
                    return store.reviewCards()
                case .extra:
                    return store.extraCards()
                case .learn:
                    return store.sessionCards()
                }
            }()
        )
    }

    private var currentCard: LearnSessionCard? { cards.first }

    private var progress: Double {
        if mode == .extra { return 1 }
        guard store.goal > 0 else { return 0 }
        return min(1, Double(store.learnedCount) / Double(store.goal))
    }

    var body: some View {
        ZStack {
            AppBackground()

            if currentCard == nil {
                summaryView
            } else {
                sessionBody
            }
        }
        .overlay(alignment: .bottom) {
            toastView
        }
        .alert("今天的学习还没完成，先离开吗？", isPresented: $showExitConfirm) {
            Button("继续学", role: .cancel) {}
            Button("先离开", role: .destructive) {
                dismiss()
            }
        } message: {
            Text("进度会保留，下次接着学。")
        }
    }

    // MARK: - 会话

    private var sessionBody: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                if let card = currentCard {
                    cardView(card)
                        .id(card.id)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 20)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                }
            }

            if let card = currentCard {
                actionBar(for: card)
            }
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
                .accessibilityLabel("关闭学习")

                Spacer()

                Text(
                    mode == .extra
                        ? "今天已学 \(store.todayLearnedCount) 个"
                        : "已学 \(store.learnedCount)/\(store.goal)"
                )
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

                Spacer()

                Color.clear.frame(width: 34, height: 34)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.peach)
                    Capsule()
                        .fill(AppTheme.coral)
                        .frame(width: geometry.size.width * progress)
                        .animation(.easeOut(duration: 0.45), value: progress)
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private func cardView(_ card: LearnSessionCard) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            sessionPill(for: card)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.word.spelling)
                        .font(.system(size: 44, weight: .semibold, design: .serif))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    HStack(spacing: 8) {
                        Text(card.word.phonetic)
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(AppTheme.secondaryInk)

                        Text(card.word.partOfSpeech)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.sageDeep)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppTheme.sageSoft)
                            .clipShape(Capsule())
                    }
                }

                Spacer(minLength: 4)

                Button {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    SpeechService.shared.speak(card.word.spelling)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.coralDeep)
                        .frame(width: 40, height: 40)
                        .background(AppTheme.peachSoft)
                        .clipShape(Circle())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("播放发音")
            }

            if showsMeaning(for: card) {
                meaningView(card.word)
                    .transition(.opacity)
            } else {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeOut(duration: 0.2)) {
                        isRevealed = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "eye.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("看释义")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(AppTheme.sageDeep)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(AppTheme.sageSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(ScaleButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard(padding: 20, radius: 26, fill: Color(hex: 0xFFF8F3))
    }

    private func sessionPill(for card: LearnSessionCard) -> some View {
        switch card.kind {
        case .new:
            return PillLabel(
                text: "新词",
                icon: "sparkles",
                tint: AppTheme.coralDeep,
                background: AppTheme.peachSoft
            )
        case .review:
            return PillLabel(
                text: "巩固",
                icon: "arrow.triangle.2.circlepath",
                tint: AppTheme.sageDeep,
                background: AppTheme.sageSoft
            )
        }
    }

    private func showsMeaning(for card: LearnSessionCard) -> Bool {
        if card.kind == .new { return true }
        return isRevealed
    }

    private func meaningView(_ word: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(word.meaning)
                .font(.system(size: 18, weight: .medium, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                Text(word.example)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(AppTheme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                Text(word.exampleTranslation)
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(AppTheme.sageSoft.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func actionBar(for card: LearnSessionCard) -> some View {
        HStack(spacing: 10) {
            Button {
                markUnknown(card)
            } label: {
                Text("还不熟")
            }
            .buttonStyle(SecondaryActionButtonStyle(tint: AppTheme.sageDeep, background: AppTheme.sageSoft))

            Button {
                markKnown(card)
            } label: {
                Text("认识了")
            }
            .buttonStyle(PrimaryButtonStyle())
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

    // MARK: - 动作

    private func markKnown(_ card: LearnSessionCard) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        didAnswer = true

        if mode == .learn || mode == .extra {
            store.markKnown(
                wordID: card.word.id,
                day: store.plan?.day ?? store.today,
                isExtra: mode == .extra
            )
        } else {
            reviewRequeued.remove(card.word.id)
        }

        showToast("记住啦，继续下一个。")
        removeFirstCard()
    }

    private func markUnknown(_ card: LearnSessionCard) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        didAnswer = true

        let exhausted: Bool
        if mode == .learn || mode == .extra {
            exhausted = store.markUnknown(wordID: card.word.id)
        } else if reviewRequeued.contains(card.word.id) {
            reviewRequeued.remove(card.word.id)
            exhausted = true
        } else {
            reviewRequeued.insert(card.word.id)
            exhausted = false
        }

        if exhausted {
            showToast("这个先放过，明天再见它。")
            removeFirstCard()
        } else {
            showToast("没关系，等会儿再复习一次。")
            isRevealed = false
            var updated = cards
            updated.removeFirst()
            updated.append(
                LearnSessionCard(
                    word: card.word,
                    kind: card.kind,
                    isSecondChance: true
                )
            )
            withAnimation(.easeInOut(duration: 0.24)) {
                cards = updated
            }
        }
    }

    private func removeFirstCard() {
        guard !cards.isEmpty else { return }
        isRevealed = false
        withAnimation(.easeInOut(duration: 0.24)) {
            _ = cards.removeFirst()
        }
    }

    private func closeTapped() {
        if mode == .review || mode == .extra || store.learnedCount >= store.goal {
            dismiss()
            return
        }
        if store.learnedCount == 0 && !didAnswer {
            dismiss()
            return
        }
        showExitConfirm = true
    }

    // MARK: - 总结

    private var summaryView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 24)

            ZStack {
                Circle()
                    .fill(mode == .review ? AppTheme.sageSoft : AppTheme.peachSoft)
                    .frame(width: 92, height: 92)
                Image(
                    systemName: mode == .review
                        ? "checkmark.seal.fill"
                        : (mode == .extra ? "sparkles" : "sun.max.fill")
                )
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(mode == .review ? AppTheme.sage : AppTheme.coral)
            }

            Text(summaryTitle)
                .font(.system(size: 27, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .multilineTextAlignment(.center)

            Text(summarySubtitle)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if mode != .review {
                Text(summaryStatLine)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.coralDeep)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7)
                    .background(AppTheme.peachSoft)
                    .clipShape(Capsule())
            }

            if mode != .review, store.pendingCount > 0 {
                Text("已记下，联网后同步。")
                    .font(.caption)
                    .foregroundStyle(AppTheme.tertiaryInk)
            }

            Spacer(minLength: 16)

            summaryActions
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 28)
    }

    @ViewBuilder
    private var summaryActions: some View {
        VStack(spacing: 12) {
            if mode == .learn, !store.isComplete {
                Button {
                    retry()
                } label: {
                    Text("再试一次")
                }
                .buttonStyle(PrimaryButtonStyle())

                secondaryButton("完成") {
                    dismiss()
                }
            } else if mode == .review {
                Button {
                    dismiss()
                } label: {
                    Text("完成")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                if store.hasMoreExtraWords {
                    Button {
                        startExtra()
                    } label: {
                        Text("继续学习")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else if mode == .learn {
                    Button {
                        startReview()
                    } label: {
                        Text("再复习一遍")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button {
                        dismiss()
                    } label: {
                        Text("完成")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }

                if mode == .learn {
                    if store.hasMoreExtraWords {
                        Button {
                            startReview()
                        } label: {
                            Text("再复习一遍")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }

                    Text("再复习不会改变今天的进度。")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.tertiaryInk)
                }

                if store.hasMoreExtraWords || mode == .learn {
                    secondaryButton("完成") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func secondaryButton(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.secondaryInk)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
    }

    private var summaryTitle: String {
        if mode == .review { return "复习完成" }
        if mode == .extra { return "这一组学完啦" }
        if store.isComplete {
            return "今天的 \(store.goal) 个词学完啦"
        }
        return "今天先到这里"
    }

    private var summarySubtitle: String {
        if mode == .review {
            return "这些词又见了一面，记得更牢了。"
        }
        if mode == .extra {
            return "今天一共学了 \(store.todayLearnedCount) 个单词，慢慢来，也是在往前走。"
        }
        if store.isComplete {
            return "慢慢来，也是在往前走。"
        }
        if store.learnedCount > 0 {
            return "已学 \(store.learnedCount) 个，还有 \(max(0, store.goal - store.learnedCount)) 个明天再见面。"
        }
        return "没关系，明天再和它们见面。"
    }

    private var summaryStatLine: String {
        if mode == .extra || store.isComplete {
            return "今天已学 \(store.todayLearnedCount) 个词"
        }
        return "已学 \(store.learnedCount)/\(store.goal)"
    }

    private func retry() {
        store.prepareRetry()
        reviewRequeued = []
        didAnswer = false
        isRevealed = false
        withAnimation(.easeInOut(duration: 0.25)) {
            cards = store.sessionCards()
        }
    }

    private func startReview() {
        mode = .review
        reviewRequeued = []
        isRevealed = false
        withAnimation(.easeInOut(duration: 0.25)) {
            cards = store.reviewCards()
        }
    }

    private func startExtra() {
        let nextCards = store.extraCards()
        guard !nextCards.isEmpty else {
            showToast("词库里的词都学过啦。")
            return
        }

        mode = .extra
        reviewRequeued = []
        didAnswer = false
        isRevealed = false
        withAnimation(.easeInOut(duration: 0.25)) {
            cards = nextCards
        }
    }

    // MARK: - Toast

    private var toastView: some View {
        Group {
            if let toast {
                Text(toast)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(AppTheme.ink.opacity(0.92))
                    .clipShape(Capsule())
                    .shadow(color: AppTheme.ink.opacity(0.16), radius: 12, x: 0, y: 5)
                    .padding(.bottom, 92)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: toast)
    }

    private func showToast(_ message: String) {
        toast = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if toast == message {
                toast = nil
            }
        }
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    var tint: Color = AppTheme.sageDeep
    var background: Color = AppTheme.sageSoft

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
