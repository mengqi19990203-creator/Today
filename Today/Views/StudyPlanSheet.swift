import SwiftUI

struct StudyPlanSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: LearningStore

    @State private var wordGoal = 15
    @State private var sentenceGoal = 5
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?

    private let wordRange = 5...50
    private let sentenceRange = 1...20

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Capsule()
                .fill(AppTheme.stroke)
                .frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("学习计划")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)

                    Text("按自己的节奏来，保存后今天就按新目标学习。")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 8)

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

            goalCard(
                icon: "text.book.closed.fill",
                tint: AppTheme.coralDeep,
                background: AppTheme.peachSoft,
                title: "每天单词",
                subtitle: "先完成这些，学完还能继续",
                value: $wordGoal,
                range: wordRange,
                step: 5,
                unit: "个词"
            )

            goalCard(
                icon: "quote.opening",
                tint: AppTheme.sageDeep,
                background: AppTheme.sageSoft,
                title: "每天句子",
                subtitle: "从词库里挑句子来读",
                value: $sentenceGoal,
                range: sentenceRange,
                step: 1,
                unit: "句"
            )

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.coralDeep)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("今天已经学得更多时，今天的进度不会减少；新目标会从明天完整生效。")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.tertiaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            Button {
                save()
            } label: {
                if isSaving {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text("保存计划")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isLoading || isSaving)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .background(AppTheme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .task {
            await load()
        }
    }

    private func goalCard(
        icon: String,
        tint: Color,
        background: Color,
        title: String,
        subtitle: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int,
        unit: String
    ) -> some View {
        VStack(spacing: 15) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(background)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)

                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 4)
            }

            HStack(spacing: 14) {
                stepButton(
                    "minus",
                    enabled: value.wrappedValue > range.lowerBound
                ) {
                    value.wrappedValue = max(
                        range.lowerBound,
                        value.wrappedValue - step
                    )
                }

                Spacer(minLength: 0)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(value.wrappedValue)")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                        .animation(
                            .easeOut(duration: 0.2),
                            value: value.wrappedValue
                        )

                    Text(unit)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 0)

                stepButton(
                    "plus",
                    enabled: value.wrappedValue < range.upperBound
                ) {
                    value.wrappedValue = min(
                        range.upperBound,
                        value.wrappedValue + step
                    )
                }
            }
            .padding(.horizontal, 4)
        }
        .softCard(padding: 16, radius: 22)
    }

    private func stepButton(
        _ symbol: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(
                    enabled ? AppTheme.ink : AppTheme.tertiaryInk
                )
                .frame(width: 38, height: 38)
                .background(
                    enabled ? AppTheme.surface : AppTheme.surface.opacity(0.55)
                )
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(AppTheme.stroke, lineWidth: 1)
                )
        }
        .buttonStyle(ScaleButtonStyle())
        .disabled(!enabled)
        .accessibilityLabel(symbol == "minus" ? "减少" : "增加")
    }

    private func load() async {
        wordGoal = snappedWordGoal(store.goal)
        sentenceGoal = min(
            sentenceRange.upperBound,
            max(sentenceRange.lowerBound, store.sentenceGoal)
        )

        do {
            let plan = try await store.fetchStudyPlan()
            wordGoal = snappedWordGoal(plan.wordGoal)
            sentenceGoal = min(
                sentenceRange.upperBound,
                max(sentenceRange.lowerBound, plan.sentenceGoal)
            )
        } catch {
            errorMessage = "读取学习计划失败，先显示今天的目标。"
        }

        isLoading = false
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        errorMessage = nil

        Task {
            do {
                try await store.saveStudyPlan(
                    wordGoal: wordGoal,
                    sentenceGoal: sentenceGoal
                )
                dismiss()
            } catch {
                errorMessage = "计划没保存成功，请再试一次。"
                isSaving = false
            }
        }
    }

    private func snappedWordGoal(_ value: Int) -> Int {
        let snapped = Int((Double(value) / 5).rounded()) * 5
        return min(wordRange.upperBound, max(wordRange.lowerBound, snapped))
    }
}
