import SwiftUI
import UIKit

struct SentenceSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: LearningStore
    let reviewMode: Bool

    @State private var cards: [SentenceItem]
    @State private var isRevealed = false
    @State private var requeued: Set<String> = []
    @State private var completed = 0
    @State private var toast: String?

    private let sessionTotal: Int

    init(store: LearningStore, review: Bool = false) {
        self.store = store

        let freshCards = store.sentenceCards
        let starting = (review || freshCards.isEmpty)
            ? store.reviewSentenceCards
            : freshCards

        self.reviewMode = review || freshCards.isEmpty
        self.sessionTotal = starting.count
        _cards = State(initialValue: starting)
    }

    private var current: SentenceItem? { cards.first }

    private var progress: Double {
        if reviewMode {
            guard sessionTotal > 0 else { return 0 }
            return min(1, Double(completed) / Double(sessionTotal))
        }
        return store.sentenceProgress
    }

    var body: some View {
        ZStack {
            AppBackground()

            if current == nil {
                summaryView
            } else {
                sessionBody
            }
        }
        .overlay(alignment: .bottom) {
            toastView
        }
    }

    // MARK: - 会话

    private var sessionBody: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                if let card = current {
                    cardView(card)
                        .id(card.id)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 20)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                }
            }

            if let card = current {
                actionBar(card)
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    dismiss()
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
                .accessibilityLabel("关闭句子学习")

                Spacer()

                Text(topBarText)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Spacer()

                Color.clear.frame(width: 34, height: 34)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.sageSoft)
                    Capsule()
                        .fill(AppTheme.sage)
                        .frame(width: geometry.size.width * progress)
                        .animation(.easeOut(duration: 0.45), value: progress)
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var topBarText: String {
        if reviewMode {
            return "已读 \(completed)/\(sessionTotal)"
        }
        return "已读 \(store.sentenceLearnedCount)/\(store.sentenceGoal)"
    }

    private func cardView(_ item: SentenceItem) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            PillLabel(
                text: reviewMode ? "再读一遍" : "今日句子",
                icon: "quote.opening",
                tint: AppTheme.sageDeep,
                background: AppTheme.sageSoft
            )

            HStack(alignment: .center, spacing: 8) {
                Text(item.word)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.coralDeep)

                Text(item.phonetic)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.tertiaryInk)

                Spacer(minLength: 4)

                Button {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    SpeechService.shared.speak(item.sentence)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.coralDeep)
                        .frame(width: 40, height: 40)
                        .background(AppTheme.peachSoft)
                        .clipShape(Circle())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("朗读句子")
            }

            Text(item.sentence)
                .font(.system(size: 28, weight: .medium, design: .serif))
                .foregroundStyle(AppTheme.ink)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)

            Text(item.meaning)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(AppTheme.sageSoft.opacity(0.7))
                .clipShape(Capsule())

            if isRevealed {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.translation)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.ink.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(AppTheme.sageSoft.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .transition(.opacity)
            } else {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeOut(duration: 0.2)) {
                        isRevealed = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "character.bubble.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("看翻译")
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

    private func actionBar(_ item: SentenceItem) -> some View {
        HStack(spacing: 10) {
            Button {
                markUnknown(item)
            } label: {
                Text("还不熟")
            }
            .buttonStyle(
                SecondaryActionButtonStyle(
                    tint: AppTheme.sageDeep,
                    background: AppTheme.sageSoft
                )
            )

            Button {
                markKnown(item)
            } label: {
                Text("读懂了")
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

    private func markKnown(_ item: SentenceItem) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        if !reviewMode {
            store.markSentenceKnown(sentenceID: item.id, day: store.today)
        }

        completed += 1
        showToast("读懂了，下一句。")
        removeFirst()
    }

    private func markUnknown(_ item: SentenceItem) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()

        if requeued.contains(item.id) {
            requeued.remove(item.id)
            completed += 1
            showToast("这句先放过，下次再读。")
            removeFirst()
        } else {
            requeued.insert(item.id)
            showToast("没关系，等会儿再读一次。")
            isRevealed = false

            var updated = cards
            updated.removeFirst()
            updated.append(item)
            withAnimation(.easeInOut(duration: 0.24)) {
                cards = updated
            }
        }
    }

    private func removeFirst() {
        guard !cards.isEmpty else { return }
        isRevealed = false
        withAnimation(.easeInOut(duration: 0.24)) {
            _ = cards.removeFirst()
        }
    }

    // MARK: - 总结

    private var summaryView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 24)

            ZStack {
                Circle()
                    .fill(AppTheme.sageSoft)
                    .frame(width: 92, height: 92)
                Image(systemName: "text.quote")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(AppTheme.sageDeep)
            }

            Text(reviewMode ? "又读完一遍" : "今天的句子读完啦")
                .font(.system(size: 27, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .multilineTextAlignment(.center)

            Text("用熟悉的词读句子，语感会慢慢长出来。")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .multilineTextAlignment(.center)

            Text(summaryStat)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.sageDeep)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(AppTheme.sageSoft)
                .clipShape(Capsule())

            if !store.pendingSentences.isEmpty {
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

    private var summaryStat: String {
        if reviewMode {
            return "这一轮读了 \(completed) 句"
        }
        return "今天已读 \(store.sentenceLearnedCount) 个句子"
    }

    @ViewBuilder
    private var summaryActions: some View {
        VStack(spacing: 12) {
            if !reviewMode, store.sentenceLearnedCount < store.sentenceGoal {
                Button {
                    restart()
                } label: {
                    Text("再试一次")
                }
                .buttonStyle(PrimaryButtonStyle())

                Button {
                    dismiss()
                } label: {
                    Text("完成")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    dismiss()
                } label: {
                    Text("完成")
                }
                .buttonStyle(PrimaryButtonStyle())

                if reviewMode {
                    Button {
                        restart()
                    } label: {
                        Text("再读一遍")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func restart() {
        let nextCards = (reviewMode ? store.reviewSentenceCards : store.sentenceCards)
        guard !nextCards.isEmpty else {
            dismiss()
            return
        }

        requeued = []
        completed = 0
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
