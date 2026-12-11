import SwiftUI

struct MeView: View {
    @ObservedObject var viewModel: MeViewModel

    @State private var showNicknameEditor = false
    @State private var didAutoOpen = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header
                profileCard
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .task {
            await viewModel.load()
        }
        .onAppear {
            guard !didAutoOpen else { return }
            didAutoOpen = true

            if ProcessInfo.processInfo.arguments.contains("--show-nickname") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    showNicknameEditor = true
                }
            }
        }
        .sheet(isPresented: $showNicknameEditor) {
            NicknameEditSheet(viewModel: viewModel)
        }
        .overlay(alignment: .bottom) {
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
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: viewModel.toast)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ME")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(AppTheme.tertiaryInk)
            Text("我的")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
            Text("今天也在慢慢变好。")
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Profile

    private var profileCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.coral, AppTheme.butter],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text(viewModel.avatarLetter)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: 52, height: 52)
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: AppTheme.coral.opacity(0.2), radius: 8, x: 0, y: 4)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(viewModel.displayName)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .lineLimit(1)
                Text("今天也在慢慢变好")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 6)

            Button {
                showNicknameEditor = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "pencil")
                        .font(.system(size: 10, weight: .bold))
                    Text("编辑")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundStyle(AppTheme.coralDeep)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(AppTheme.peachSoft)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel("编辑昵称")
        }
        .softCard(padding: 16, radius: 22)
    }

    private var footer: some View {
        Text("Today")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(AppTheme.tertiaryInk)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
    }
}
