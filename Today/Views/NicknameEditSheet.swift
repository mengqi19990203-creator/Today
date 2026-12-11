import SwiftUI

struct NicknameEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: MeViewModel

    @State private var name: String
    @FocusState private var isFocused: Bool

    init(viewModel: MeViewModel) {
        self.viewModel = viewModel
        _name = State(initialValue: viewModel.displayName)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && !viewModel.isSavingName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule()
                .fill(AppTheme.stroke)
                .frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack {
                Text("怎么称呼你？")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .frame(width: 32, height: 32)
                        .background(AppTheme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(viewModel.isSavingName)
                .accessibilityLabel("关闭")
            }

            Text("昵称会显示在「我的」页上。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)

            VStack(alignment: .trailing, spacing: 6) {
                TextField("例如 小晴", text: $name)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .focused($isFocused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .background(AppTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AppTheme.stroke, lineWidth: 1)
                    )
                    .onChange(of: name) { newValue in
                        if newValue.count > 24 {
                            name = String(newValue.prefix(24))
                        }
                        viewModel.clearNameError()
                    }

                Text("\(name.count)/24")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }

            if let error = viewModel.nameError {
                Text(error)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.coralDeep)
            }

            Spacer(minLength: 0)

            Button {
                Task {
                    let success = await viewModel.updateName(name)
                    if success {
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    if viewModel.isSavingName {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    }
                    Text(viewModel.isSavingName ? "保存中…" : "保存")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canSave)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 20)
        .background(AppTheme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .task {
            viewModel.clearNameError()
            try? await Task.sleep(nanoseconds: 350_000_000)
            isFocused = true
        }
    }
}
