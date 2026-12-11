import SwiftUI

struct TodayLearnedSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: LearningStore

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        if store.isLoadingLearnedToday,
                           store.learnedTodayWords.isEmpty,
                           store.learnedTodaySentences.isEmpty {
                            loadingView
                        } else if store.learnedTodayWords.isEmpty,
                                  store.learnedTodaySentences.isEmpty {
                            emptyView
                        } else {
                            if !store.learnedTodayWords.isEmpty {
                                wordSection
                            }
                            if !store.learnedTodaySentences.isEmpty {
                                sentenceSection
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 32)
                }
                .refreshable {
                    await store.loadLearnedToday()
                }
            }
        }
        .task {
            await store.loadLearnedToday()
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("今天学过的")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Text(
                    "单词 \(store.learnedTodayWords.count) 个 · 句子 \(store.learnedTodaySentences.count) 句"
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .frame(width: 32, height: 32)
                    .background(AppTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(AppTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel("关闭")
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 12)
    }

    private var wordSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(
                "单词",
                count: store.learnedTodayWords.count,
                icon: "text.book.closed.fill"
            )

            VStack(spacing: 8) {
                ForEach(store.learnedTodayWords) { word in
                    wordRow(word)
                }
            }
        }
    }

    private func wordRow(_ word: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(word.spelling)
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(AppTheme.ink)

                Text(word.phonetic)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.tertiaryInk)

                Spacer(minLength: 4)

                Image(systemName: word.isNewWord ? "sparkles" : "checkmark.circle.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(
                        word.isNewWord ? AppTheme.coralDeep : AppTheme.sage
                    )
            }

            Text(word.meaning)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
    }

    private var sentenceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(
                "句子",
                count: store.learnedTodaySentences.count,
                icon: "quote.opening"
            )

            VStack(spacing: 8) {
                ForEach(store.learnedTodaySentences) { item in
                    sentenceRow(item)
                }
            }
        }
    }

    private func sentenceRow(_ item: SentenceItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(item.word)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.coralDeep)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(AppTheme.peachSoft)
                .clipShape(Capsule())

            Text(item.sentence)
                .font(.system(size: 16, weight: .medium, design: .serif))
                .foregroundStyle(AppTheme.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text(item.translation)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
    }

    private func sectionTitle(
        _ title: String,
        count: Int,
        icon: String
    ) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(AppTheme.coralDeep)

            Text(title)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            Text("\(count)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.secondaryInk)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(AppTheme.peachSoft)
                .clipShape(Capsule())
        }
    }

    private var loadingView: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(AppTheme.coral)
            Text("正在整理今天学过的内容…")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "book.closed")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(AppTheme.tertiaryInk)
            Text("今天还没有学完的单词。")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.secondaryInk)
            Text("学完一个词，它就会出现在这里。")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.tertiaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}
