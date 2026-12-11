import SwiftUI
import UIKit

struct PlayLibrarySheet: View {
    @ObservedObject var store: CalendarStore
    let date: Date

    @Environment(\.dismiss) private var dismiss
    @State private var selectedKind: CalendarPlayKind?
    @State private var favoritesOnly = false

    private let calendar = Calendar.current
    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    filterBar
                    if filteredPlays.isEmpty {
                        emptyState
                    } else {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(filteredPlays) { play in
                                playCard(play)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("玩法库")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Text("\(CalendarPlaybook.plays.count) 个玩法 · 遇到喜欢的点一下心")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.92))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(AppTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭玩法库")
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                filterChip(
                    title: "全部",
                    icon: "square.grid.2x2",
                    isSelected: selectedKind == nil && !favoritesOnly,
                    tint: AppTheme.coralDeep,
                    background: AppTheme.peachSoft
                ) {
                    selectedKind = nil
                    favoritesOnly = false
                }

                ForEach(CalendarPlayKind.allCases, id: \.self) { kind in
                    filterChip(
                        title: kind.title,
                        icon: kind.symbol,
                        isSelected: selectedKind == kind && !favoritesOnly,
                        tint: kind.tint,
                        background: kind.soft
                    ) {
                        selectedKind = kind
                        favoritesOnly = false
                    }
                }

                filterChip(
                    title: "收藏 \(store.favoritePlayIDs.count)",
                    icon: favoritesOnly ? "heart.fill" : "heart",
                    isSelected: favoritesOnly,
                    tint: AppTheme.coralDeep,
                    background: AppTheme.peachSoft
                ) {
                    favoritesOnly.toggle()
                    if favoritesOnly {
                        selectedKind = nil
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func filterChip(
        title: String,
        icon: String,
        isSelected: Bool,
        tint: Color,
        background: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                action()
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 8, weight: .bold))
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
            }
            .foregroundStyle(isSelected ? Color.white : tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(isSelected ? tint : background)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: favoritesOnly ? "heart" : "sparkles")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(AppTheme.tertiaryInk)

            Text(favoritesOnly ? "还没有收藏" : "这个类别还没有玩法")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.secondaryInk)

            Text("遇到喜欢的点一下心，就会留在这里。")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AppTheme.tertiaryInk)

            if favoritesOnly {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        favoritesOnly = false
                    }
                } label: {
                    Text("看看全部玩法")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .softCard(padding: 16, radius: 22)
    }

    private func playCard(_ play: CalendarPlay) -> some View {
        let favorite = store.isFavorite(play)
        let isCurrent = store.play(for: date).id == play.id

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                PillLabel(
                    text: play.kind.title,
                    icon: play.kind.symbol,
                    tint: play.kind.tint,
                    background: play.kind.soft
                )

                Spacer(minLength: 0)

                Button {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.7)) {
                        store.toggleFavorite(play)
                    }
                } label: {
                    Image(systemName: favorite ? "heart.fill" : "heart")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(
                            favorite ? AppTheme.coral : AppTheme.tertiaryInk
                        )
                        .frame(width: 26, height: 26)
                        .background(
                            favorite
                                ? AppTheme.peachSoft
                                : AppTheme.background.opacity(0.8)
                        )
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(favorite ? "取消收藏 \(play.title)" : "收藏 \(play.title)")
            }

            Text(play.title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(2)

            Text(play.detail)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(3)

            Spacer(minLength: 0)

            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                store.setPlayID(play.id, for: date)
                dismiss()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: isCurrent ? "checkmark" : "arrow.down.to.line")
                        .font(.system(size: 8, weight: .bold))
                    Text(isCurrent ? "正在用" : useText)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .foregroundStyle(isCurrent ? Color.white : play.kind.tint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(isCurrent ? play.kind.tint : play.kind.soft)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(useText)\(play.title)")
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 172, alignment: .topLeading)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    isCurrent
                        ? play.kind.tint.opacity(0.35)
                        : AppTheme.stroke,
                    lineWidth: isCurrent ? 1.2 : 1
                )
        )
    }

    private var filteredPlays: [CalendarPlay] {
        var list = CalendarPlaybook.plays(in: selectedKind)
        if favoritesOnly {
            list = list.filter { store.favoritePlayIDs.contains($0.id) }
        }
        return list
    }

    private var useText: String {
        if calendar.isDateInToday(date) {
            return "用这个"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "用到 M月d日"
        return formatter.string(from: date)
    }
}
