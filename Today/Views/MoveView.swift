import SwiftUI
import UIKit

struct MoveView: View {
    @ObservedObject var viewModel: TodayViewModel
    var onOpenToday: () -> Void = {}

    @State private var sessionPlan: WorkoutPlan?
    @State private var showHistory = false
    @State private var didRunDebugActions = false

    private var recommendedPlan: WorkoutPlan {
        WorkoutPlan.recommended(for: viewModel.weather)
    }

    private var todayRecord: WorkoutRecord? {
        viewModel.todayWorkoutRecord
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                header
                recommendationCard
                weekCard
                menuSection
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .task {
            await viewModel.refresh()
        }
        .onAppear(perform: runDebugActionsIfNeeded)
        .fullScreenCover(item: $sessionPlan) { plan in
            WorkoutSessionView(plan: plan) { minutes in
                viewModel.markWorkoutDone(plan: plan, minutes: minutes)
                sessionPlan = nil
            }
        }
        .sheet(isPresented: $showHistory) {
            WorkoutHistorySheet(records: viewModel.workoutRecords)
        }
        .overlay(alignment: .bottom) {
            toastView
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: viewModel.toast)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("MOVE")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(AppTheme.tertiaryInk)

            Text("运动")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            Text("按今天的天气和体感，给你挑一项刚刚好的。")
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 今日推荐

    private var recommendationCard: some View {
        let plan = recommendedPlan

        return VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 8) {
                PillLabel(
                    text: viewModel.weather.isIndoorRecommended ? "今天优先室内" : "天气适合出门",
                    icon: viewModel.weather.isIndoorRecommended ? "house.fill" : "sun.max.fill",
                    tint: plan.tint,
                    background: plan.background
                )

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: "location.fill")
                        .font(.system(size: 8, weight: .bold))
                    Text(viewModel.weather.city)
                        .lineLimit(1)
                    Text("· \(Int(viewModel.weather.temperature.rounded()))°")
                }
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.secondaryInk)
            }

            HStack(alignment: .top, spacing: 13) {
                IconTile(
                    symbol: plan.symbol,
                    tint: plan.tint,
                    background: plan.background,
                    size: 54
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.title)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(plan.subtitle)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(weatherReason)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(plan.tint)
                }

                Spacer(minLength: 2)

                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(plan.minutes)")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("分钟")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
            }

            HStack(spacing: 8) {
                ForEach(plan.blocks) { block in
                    MoveBlockChip(block: block, tint: plan.tint, background: plan.background)
                }
            }

            if let record = todayRecord {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("今天已完成 · \(record.title) · \(record.minutes) 分钟")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(AppTheme.sageDeep)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(AppTheme.sageSoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Button {
                start(plan)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text(todayRecord == nil ? "开始跟练" : "再来一组")
                }
            }
            .buttonStyle(PrimaryButtonStyle(tint: plan.tint))

            Text("按体感推荐，也可以从下面的菜单里换一项。")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.tertiaryInk)
        }
        .softCard(padding: 18, radius: 26)
    }

    private var weatherReason: String {
        if viewModel.weather.isIndoorRecommended {
            return "\(viewModel.weather.recommendationReason) · 室内更舒服"
        }
        return "\(viewModel.weather.recommendationReason) · 出门走走吧"
    }

    // MARK: - 这一周

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("这一周")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("动一动就好，不用每天都完美")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 8)

                HStack(spacing: 7) {
                    Text("\(viewModel.weekWorkoutDays)/7 天")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.tertiaryInk)

                    Button {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        showHistory = true
                    } label: {
                        HStack(spacing: 3) {
                            Text("查看历史")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 7, weight: .bold))
                        }
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleButtonStyle())
                    .accessibilityLabel("查看训练历史")
                }
            }

            HStack(spacing: 5) {
                ForEach(viewModel.weekWorkoutStatuses) { status in
                    weekDayCell(status)
                }
            }

            HStack(spacing: 10) {
                weekStat(
                    value: "\(viewModel.weekWorkoutMinutes)",
                    unit: "分钟",
                    label: "本周时长",
                    icon: "clock.fill",
                    tint: AppTheme.coralDeep,
                    background: AppTheme.peachSoft
                )
                weekStat(
                    value: "\(viewModel.workoutStreak)",
                    unit: "天",
                    label: "连续运动",
                    icon: "flame.fill",
                    tint: AppTheme.sageDeep,
                    background: AppTheme.sageSoft
                )
            }

            if viewModel.weekWorkoutDays == 0 {
                Text("从今天开始，哪怕只动五分钟也算数。")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }
        }
        .softCard(padding: 18, radius: 24)
    }

    private func weekDayCell(_ status: WorkoutDayStatus) -> some View {
        VStack(spacing: 5) {
            Text(weekdayText(status.date))
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(status.isToday ? AppTheme.coralDeep : AppTheme.tertiaryInk)

            ZStack {
                Circle()
                    .fill(status.record == nil ? AppTheme.background : AppTheme.sage)

                if let record = status.record {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .accessibilityLabel("\(record.minutes) 分钟")
                } else {
                    Text(dayNumber(status.date))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(status.isToday ? AppTheme.coralDeep : AppTheme.secondaryInk)
                }
            }
            .frame(width: 32, height: 32)
            .overlay(
                Circle()
                    .stroke(
                        status.isToday ? AppTheme.coral : AppTheme.stroke,
                        lineWidth: status.isToday ? 1.5 : 1
                    )
            )

            Text(status.record.map { "\($0.minutes)'" } ?? " ")
                .font(.system(size: 8, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.tertiaryInk)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func weekStat(
        value: String,
        unit: String,
        label: String,
        icon: String,
        tint: Color,
        background: Color
    ) -> some View {
        HStack(spacing: 9) {
            ZStack {
                Circle().fill(background)
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text(unit)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(AppTheme.background.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func weekdayText(_ date: Date) -> String {
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        let index = Calendar.current.component(.weekday, from: date) - 1
        return "周" + symbols[max(0, min(index, symbols.count - 1))]
    }

    private func dayNumber(_ date: Date) -> String {
        "\(Calendar.current.component(.day, from: date))"
    }

    // MARK: - 训练菜单

    private var menuSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "训练菜单",
                subtitle: "按状态挑一项，随时开始",
                trailing: "共 \(WorkoutPlan.all.count) 项"
            )

            VStack(spacing: 0) {
                ForEach(Array(WorkoutPlan.all.enumerated()), id: \.element.id) { index, plan in
                    menuRow(plan)

                    if index != WorkoutPlan.all.count - 1 {
                        Divider()
                            .overlay(AppTheme.stroke)
                            .padding(.leading, 60)
                    }
                }
            }
            .padding(.vertical, 4)
            .softCard(padding: 10, radius: 24)
        }
    }

    private func menuRow(_ plan: WorkoutPlan) -> some View {
        Button {
            start(plan)
        } label: {
            HStack(spacing: 12) {
                IconTile(
                    symbol: plan.symbol,
                    tint: plan.tint,
                    background: plan.background,
                    size: 42
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(plan.title)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        if plan.id == recommendedPlan.id {
                            PillLabel(
                                text: "推荐",
                                icon: "sparkles",
                                tint: plan.tint,
                                background: plan.background
                            )
                        }

                        if todayRecord?.planID == plan.id {
                            PillLabel(
                                text: "今天做过",
                                tint: AppTheme.sageDeep,
                                background: AppTheme.sageSoft
                            )
                        }
                    }

                    Text(plan.subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .lineLimit(1)

                    Text(plan.blockSummary)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(AppTheme.tertiaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                VStack(spacing: 2) {
                    Text("\(plan.minutes)'")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(plan.tint)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel("\(plan.title)，\(plan.minutes) 分钟，\(plan.placeLabel)")
    }

    // MARK: - 底部

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                onOpenToday()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("回到今天")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(AppTheme.secondaryInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(AppTheme.surface)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(AppTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(ScaleButtonStyle())

            Text("运动是为了舒服，不是为了完成数字。")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.tertiaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private var toastView: some View {
        Group {
            if let toast = viewModel.toast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(toast)
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.ink.opacity(0.93))
                .clipShape(Capsule())
                .shadow(color: AppTheme.ink.opacity(0.18), radius: 14, x: 0, y: 6)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - 动作

    private func start(_ plan: WorkoutPlan) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        sessionPlan = plan
    }

    private func runDebugActionsIfNeeded() {
        guard !didRunDebugActions else { return }
        didRunDebugActions = true

        let arguments = ProcessInfo.processInfo.arguments

        if arguments.contains("--show-workout-session") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                start(recommendedPlan)
            }
        }

        if arguments.contains("--show-workout-history") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                showHistory = true
            }
        }

        if arguments.contains("--workout-demo-done") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                viewModel.markWorkoutDone(
                    plan: recommendedPlan,
                    minutes: recommendedPlan.minutes
                )
            }
        }
    }
}

private struct MoveBlockChip: View {
    let block: WorkoutBlock
    let tint: Color
    let background: Color

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(background)
                Image(systemName: block.symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 0) {
                Text("\(block.minutes)'")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Text(block.title)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.background.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
