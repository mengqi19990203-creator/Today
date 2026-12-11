import SwiftUI

struct SentenceDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let item: SentenceItem
    let isLearned: Bool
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
                        text: isLearned ? "已读" : "今日句子",
                        icon: isLearned
                            ? "checkmark.seal.fill"
                            : "quote.opening",
                        tint: isLearned
                            ? AppTheme.sageDeep
                            : AppTheme.coralDeep,
                        background: isLearned
                            ? AppTheme.sageSoft
                            : AppTheme.peachSoft
                    )
                    PillLabel(
                        text: item.word,
                        icon: "book.closed.fill",
                        tint: AppTheme.secondaryInk,
                        background: AppTheme.surface
                    )
                }

                Spacer()

                Button(action: onSpeak) {
                    HStack(spacing: 5) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("朗读")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(AppTheme.coralDeep)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(AppTheme.peachSoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("朗读句子")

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

            Text(item.sentence)
                .font(.system(size: 26, weight: .medium, design: .serif))
                .foregroundStyle(AppTheme.ink)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.translation)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .softCard(padding: 15, radius: 18, fill: AppTheme.sageSoft.opacity(0.55))

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.word)
                        .font(.system(size: 18, weight: .semibold, design: .serif))
                        .foregroundStyle(AppTheme.ink)

                    Text(item.phonetic)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppTheme.secondaryInk)

                    Spacer(minLength: 0)
                }

                Text(item.meaning)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("句子学习请在会话里完成，这里只是看看。")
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
