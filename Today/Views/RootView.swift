import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case today
    case learn
    case move
    case me

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "今天"
        case .learn: return "学习"
        case .move: return "运动"
        case .me: return "我的"
        }
    }

    var symbol: String {
        switch self {
        case .today: return "sun.max.fill"
        case .learn: return "book.closed.fill"
        case .move: return "figure.walk"
        case .me: return "person.fill"
        }
    }
}

struct RootView: View {
    @State private var selection: AppTab
    @StateObject private var todayViewModel: TodayViewModel
    @StateObject private var learningStore: LearningStore
    @StateObject private var calendarStore: CalendarStore
    @StateObject private var meViewModel: MeViewModel

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let initial: AppTab
        if arguments.contains("--tab-learn") {
            initial = .learn
        } else if arguments.contains("--tab-me") {
            initial = .me
        } else if arguments.contains("--tab-move") {
            initial = .move
        } else {
            initial = .today
        }

        let learning = LearningStore()
        _learningStore = StateObject(wrappedValue: learning)
        _todayViewModel = StateObject(wrappedValue: TodayViewModel(learning: learning))
        _calendarStore = StateObject(wrappedValue: CalendarStore())
        _meViewModel = StateObject(wrappedValue: MeViewModel())
        _selection = State(initialValue: initial)
    }

    var body: some View {
        ZStack {
            AppBackground()
            content
        }
        .overlay(alignment: .top) {
            if selection != .today {
                LinearGradient(
                    colors: [AppTheme.background, AppTheme.background.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 54)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(selection: $selection)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 2)
                .background(
                    LinearGradient(
                        colors: [
                            AppTheme.background.opacity(0),
                            AppTheme.background.opacity(0.94),
                            AppTheme.background
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea(edges: .bottom)
                )
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selection {
        case .today:
            TodayView(
                viewModel: todayViewModel,
                calendar: calendarStore,
                onOpenTab: { tab in
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        selection = tab
                    }
                }
            )
        case .learn:
            LearnView(store: learningStore)
        case .move:
            MoveView(
                viewModel: todayViewModel,
                onOpenToday: {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        selection = .today
                    }
                }
            )
        case .me:
            MeView(viewModel: meViewModel)
        }
    }
}

struct FloatingTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        selection = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 16, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(selection == tab ? Color.white : AppTheme.secondaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(selection == tab ? AppTheme.coral : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(
            Capsule()
                .fill(Color.white.opacity(0.97))
                .shadow(color: AppTheme.shadow, radius: 18, x: 0, y: 8)
        )
        .overlay(
            Capsule()
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
    }
}

