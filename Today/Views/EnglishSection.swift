import SwiftUI

struct WordOfTheDayCard: View {
    let word: WordEntry
    let isNew: Bool
    let onSpeak: () -> Void
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PillLabel(
                    text: isNew ? "新词" : "巩固",
                    icon: isNew ? "sparkles" : "arrow.triangle.2.circlepath",
                    tint: isNew ? AppTheme.coralDeep : AppTheme.sageDeep,
                    background: isNew ? AppTheme.peachSoft : AppTheme.sageSoft
                )

                Spacer()

                Button(action: onSpeak) {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.coralDeep)
                        .frame(width: 34, height: 34)
                        .background(AppTheme.peachSoft)
                        .clipShape(Circle())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("播放发音")
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(word.spelling)
                    .font(.system(size: 44, weight: .semibold, design: .serif))
                    .foregroundStyle(AppTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                HStack(spacing: 8) {
                    Text(word.phonetic)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppTheme.secondaryInk)

                    Text(word.partOfSpeech)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.sageDeep)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(AppTheme.sageSoft)
                        .clipShape(Capsule())
                }
            }

            Text(word.meaning)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(AppTheme.ink.opacity(0.9))

            HStack(spacing: 6) {
                Image(systemName: "text.quote")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(AppTheme.sage)
                Text(word.example)
                    .font(.system(size: 13, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(AppTheme.ink.opacity(0.78))
                    .lineLimit(2)
            }

            Button(action: onContinue) {
                HStack(spacing: 6) {
                    Text("继续学习")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.coralDeep)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(AppTheme.peachSoft)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .softCard(padding: 17, radius: 26, fill: Color(hex: 0xFFF8F3))
    }
}

struct WordCompletionCard: View {
    let goal: Int
    let learnedTotal: Int
    let onReview: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PillLabel(
                    text: "已完成",
                    icon: "checkmark.seal.fill",
                    tint: AppTheme.sageDeep,
                    background: AppTheme.sageSoft
                )
                Spacer()
            }

            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(AppTheme.peachSoft)
                        .frame(width: 48, height: 48)
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppTheme.coral)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("今天的词都学完啦")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("\(goal) 个词都记住了，今天一共学了 \(learnedTotal) 个。")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: onReview) {
                HStack(spacing: 6) {
                    Text("回顾今天的词")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.coralDeep)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(AppTheme.peachSoft)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .softCard(padding: 17, radius: 26, fill: Color(hex: 0xFFF8F3))
    }
}

struct WordPlanPlaceholderCard: View {
    let isOffline: Bool
    let isLoading: Bool
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PillLabel(
                    text: "今日英语",
                    icon: "book.closed.fill",
                    tint: AppTheme.coralDeep,
                    background: AppTheme.peachSoft
                )
                Spacer()
            }

            Text(isLoading ? "正在准备今天的词单…" : "今天的词单还没准备好")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            Text(
                isLoading
                    ? "稍等一下"
                    : (isOffline ? "连上网络再试。" : "稍后再试试，或者检查一下网络。")
            )
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(AppTheme.secondaryInk)

            if !isLoading {
                Button(action: onRetry) {
                    HStack(spacing: 6) {
                        Text("再试一次")
                        Spacer()
                        Image(systemName: "arrow.clockwise")
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.coralDeep)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(AppTheme.peachSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(ScaleButtonStyle())
            }
        }
        .softCard(padding: 17, radius: 26, fill: Color(hex: 0xFFF8F3))
    }
}

struct WordChip: View {
    let word: WordEntry

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: word.isReviewed ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(word.isReviewed ? AppTheme.sage : AppTheme.tertiaryInk)
            Text(word.spelling)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(AppTheme.surface)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
    }
}

struct WordDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let word: WordEntry
    let onSpeak: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Capsule()
                .fill(AppTheme.stroke)
                .frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack {
                HStack(spacing: 6) {
                    PillLabel(
                        text: word.isNewWord ? "新词" : "巩固",
                        icon: word.isNewWord ? "sparkles" : "arrow.triangle.2.circlepath",
                        tint: word.isNewWord ? AppTheme.coralDeep : AppTheme.sageDeep,
                        background: word.isNewWord ? AppTheme.peachSoft : AppTheme.sageSoft
                    )
                    PillLabel(
                        text: word.tag,
                        icon: "bookmark.fill",
                        tint: AppTheme.secondaryInk,
                        background: AppTheme.surface
                    )
                }

                Spacer()

                Button(action: onSpeak) {
                    HStack(spacing: 5) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("听发音")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(AppTheme.coralDeep)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(AppTheme.peachSoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("播放发音")

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .frame(width: 28, height: 28)
                        .background(AppTheme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("关闭")
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(word.spelling)
                    .font(.system(size: 46, weight: .semibold, design: .serif))
                    .foregroundStyle(AppTheme.ink)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(word.phonetic)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppTheme.secondaryInk)
                    Text(word.partOfSpeech)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.sageDeep)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(AppTheme.sageSoft)
                        .clipShape(Capsule())
                }
            }

            Text(word.meaning)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            VStack(alignment: .leading, spacing: 6) {
                Text(word.example)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(AppTheme.ink.opacity(0.85))
                Text(word.exampleTranslation)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
            }
            .softCard(padding: 15, radius: 18, fill: AppTheme.sageSoft.opacity(0.55))

            Text("今天的学习请在会话里完成，这里只是看看。")
                .font(.caption2)
                .foregroundStyle(AppTheme.tertiaryInk)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .background(AppTheme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }
}
