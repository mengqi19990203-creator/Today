import SwiftUI

struct WorkoutCard: View {
    let plan: WorkoutPlan
    let isDone: Bool
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                IconTile(
                    symbol: plan.symbol,
                    tint: plan.tint,
                    background: plan.background,
                    size: 50
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(plan.title)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        PillLabel(
                            text: plan.placeLabel,
                            icon: plan.isOutdoor ? "sun.max.fill" : "house.fill",
                            tint: plan.tint,
                            background: plan.background
                        )
                    }
                    Text(plan.subtitle)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 2)

                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(plan.minutes)")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("分钟")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
            }

            HStack(spacing: 8) {
                ForEach(plan.blocks) { block in
                    WorkoutBlockView(block: block, tint: plan.tint)
                }
            }

            Button(action: onStart) {
                HStack(spacing: 6) {
                    Image(systemName: isDone ? "checkmark.circle.fill" : "play.fill")
                    Text(isDone ? "今天已完成 · 再来一次" : "开始跟练")
                }
            }
            .buttonStyle(PrimaryButtonStyle(tint: isDone ? AppTheme.sage : AppTheme.coral))
        }
        .softCard(padding: 17, radius: 26)
    }
}

private struct WorkoutBlockView: View {
    let block: WorkoutBlock
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.12))
                Image(systemName: block.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 0) {
                Text("\(block.minutes)'")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Text(block.title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.background.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct WorkoutMiniCard: View {
    let plan: WorkoutPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                IconTile(
                    symbol: plan.symbol,
                    tint: plan.tint,
                    background: plan.background,
                    size: 32
                )
                Spacer()
                Text("\(plan.minutes)'")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Text(plan.title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            Text(plan.subtitle)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .lineLimit(1)
        }
        .frame(width: 142, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(AppTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
        .shadow(color: AppTheme.shadow.opacity(0.55), radius: 10, x: 0, y: 5)
    }
}

struct WorkoutDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let plan: WorkoutPlan
    let isDone: Bool
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Capsule()
                .fill(AppTheme.stroke)
                .frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack(alignment: .top, spacing: 14) {
                IconTile(
                    symbol: plan.symbol,
                    tint: plan.tint,
                    background: plan.background,
                    size: 54
                )
                VStack(alignment: .leading, spacing: 6) {
                    Text(plan.title)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    HStack(spacing: 6) {
                        PillLabel(
                            text: "\(plan.minutes) 分钟",
                            icon: "clock.fill",
                            tint: plan.tint,
                            background: plan.background
                        )
                        PillLabel(
                            text: plan.intensity,
                            icon: "speedometer",
                            tint: AppTheme.coralDeep,
                            background: AppTheme.peachSoft
                        )
                    }
                }
                Spacer(minLength: 0)
            }

            Text(plan.subtitle)
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryInk)

            VStack(spacing: 0) {
                ForEach(plan.blocks) { block in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(plan.background)
                            Image(systemName: block.symbol)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(plan.tint)
                        }
                        .frame(width: 38, height: 38)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(block.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.ink)
                            Text("跟着节拍慢慢来")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondaryInk)
                        }

                        Spacer()

                        Text("\(block.minutes) 分钟")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                    .padding(.vertical, 10)

                    if block.id != plan.blocks.last?.id {
                        Divider()
                            .overlay(AppTheme.stroke)
                    }
                }
            }
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(AppTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(AppTheme.stroke, lineWidth: 1)
            )

            HStack(spacing: 7) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppTheme.coral)
                Text("以舒服为准，不舒服就停下来休息。")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            if isDone {
                Text("今天已经完成过一次，再练也会记录。")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }

            Spacer(minLength: 0)

            Button {
                onStart()
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text(isDone ? "再练一次" : "开始跟练")
                }
            }
            .buttonStyle(PrimaryButtonStyle(tint: plan.tint))
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .background(AppTheme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }
}
