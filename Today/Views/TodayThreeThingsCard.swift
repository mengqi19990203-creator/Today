import SwiftUI
import UIKit

struct TodayThreeThingsCard: View {
    let learnedToday: Int
    let dailyGoal: Int
    let learningProgress: Double
    let learningDone: Bool
    let workoutDone: Bool
    let workoutMinutes: Int?
    let calendarRecord: CalendarDayRecord
    let calendarDone: Bool

    let onOpenLearn: () -> Void
    let onOpenMove: () -> Void
    let onOpenCalendar: () -> Void

    @State private var stampScale: CGFloat = 1

    private var completedCount: Int {
        var count = 0
        if learningDone { count += 1 }
        if workoutDone { count += 1 }
        if calendarDone { count += 1 }
        return count
    }

    private var allDone: Bool {
        completedCount == 3
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("今天的三件小事")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Spacer(minLength: 4)

                if allDone {
                    PillLabel(
                        text: "今天圆满了",
                        icon: "sparkles",
                        tint: AppTheme.sageDeep,
                        background: AppTheme.sageSoft
                    )
                } else {
                    Text("\(completedCount)/3")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                        .contentTransition(.numericText())
                }
            }

            taskRow(
                icon: "book.closed.fill",
                iconTint: AppTheme.coralDeep,
                iconBackground: AppTheme.peachSoft,
                title: "学习",
                subtitle: learningSubtitle,
                isDone: learningDone,
                action: onOpenLearn
            ) {
                ZStack {
                    ProgressRing(
                        progress: learningProgress,
                        lineWidth: 3,
                        tint: learningDone ? AppTheme.sage : AppTheme.coral,
                        track: AppTheme.peachSoft
                    )
                    .frame(width: 26, height: 26)

                    Text("\(learnedToday)")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                }
            }

            Divider()
                .overlay(AppTheme.stroke)
                .padding(.leading, 44)

            taskRow(
                icon: "figure.walk",
                iconTint: AppTheme.sageDeep,
                iconBackground: AppTheme.sageSoft,
                title: "运动",
                subtitle: workoutSubtitle,
                isDone: workoutDone,
                action: onOpenMove
            ) {
                Image(systemName: workoutDone ? "checkmark.seal.fill" : "chevron.right")
                    .font(.system(size: workoutDone ? 17 : 9, weight: .bold))
                    .foregroundStyle(
                        workoutDone ? AppTheme.sage : AppTheme.tertiaryInk
                    )
                    .scaleEffect(workoutDone ? stampScale : 1)
            }

            Divider()
                .overlay(AppTheme.stroke)
                .padding(.leading, 44)

            taskRow(
                icon: "calendar",
                iconTint: AppTheme.sky,
                iconBackground: AppTheme.skySoft,
                title: "日历",
                subtitle: calendarSubtitle,
                isDone: calendarDone,
                action: onOpenCalendar
            ) {
                if let mood = calendarRecord.mood, !mood.isEmpty {
                    Text(mood)
                        .font(.system(size: 16))
                } else {
                    Image(systemName: calendarDone ? "checkmark.seal.fill" : "chevron.right")
                        .font(.system(size: calendarDone ? 16 : 9, weight: .bold))
                        .foregroundStyle(
                            calendarDone ? AppTheme.sage : AppTheme.tertiaryInk
                        )
                }
            }

            if completedCount == 0 {
                Text("从一件小事开始，今天就会慢慢亮起来。")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
                    .padding(.leading, 2)
            }
        }
        .softCard(
            padding: 15,
            radius: 24,
            fill: allDone ? AppTheme.sageSoft.opacity(0.52) : AppTheme.surface
        )
        .onChange(of: workoutDone) { done in
            guard done else { return }
            bounceStamp()
        }
        .onChange(of: calendarDone) { done in
            guard done else { return }
            bounceStamp()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: allDone)
    }

    private var learningSubtitle: String {
        if learnedToday <= 0 { return "还没开始" }
        if learningDone { return "今天的词都学完了" }
        return "已学 \(learnedToday)/\(dailyGoal) 词"
    }

    private var workoutSubtitle: String {
        guard workoutDone else { return "还没动" }
        if let minutes = workoutMinutes {
            return "已完成 · \(minutes) 分钟"
        }
        return "已完成"
    }

    private var calendarSubtitle: String {
        if calendarDone { return "已盖章" }
        if let mood = calendarRecord.mood, !mood.isEmpty {
            return "心情 \(mood)"
        }
        if !calendarRecord.trimmedNote.isEmpty {
            return "留了一句话"
        }
        if !calendarRecord.doodle.isEmpty {
            return "画了一笔"
        }
        return "还没翻开"
    }

    private func taskRow<Accessory: View>(
        icon: String,
        iconTint: Color,
        iconBackground: Color,
        title: String,
        subtitle: String,
        isDone: Bool,
        action: @escaping () -> Void,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            action()
        } label: {
            HStack(spacing: 11) {
                IconTile(
                    symbol: icon,
                    tint: iconTint,
                    background: iconBackground,
                    size: 34
                )

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.ink)

                        if isDone {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(AppTheme.sage)
                        }
                    }

                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                accessory()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)，\(subtitle)，\(isDone ? "已完成" : "未完成")")
        .accessibilityAddTraits(.isButton)
    }

    private func bounceStamp() {
        withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) {
            stampScale = 1.12
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
                stampScale = 1
            }
        }
    }
}
