import SwiftUI

struct CityPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: TodayViewModel

    @State private var query = ""
    @State private var results: [City] = []
    @State private var isSearching = false
    @State private var searchMessage: String?
    @State private var locationMessage: String?
    @FocusState private var searchFocused: Bool

    private let columns = [
        GridItem(.adaptive(minimum: 104), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule()
                .fill(AppTheme.stroke)
                .frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("选择城市")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("天气会按你选择的城市更新")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                }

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
                        .overlay(Circle().stroke(AppTheme.stroke, lineWidth: 1))
                }
                .buttonStyle(ScaleButtonStyle())
            }

            Button {
                Task {
                    locationMessage = nil
                    let success = await viewModel.useCurrentLocation()
                    if success {
                        dismiss()
                    } else {
                        locationMessage = "没有拿到定位，请检查系统权限，或直接选择城市"
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "location.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.sageDeep)
                        .frame(width: 32, height: 32)
                        .background(AppTheme.sageSoft)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("使用当前位置")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.ink)
                        Text("需要定位权限，只在 App 使用期间获取")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryInk)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppTheme.tertiaryInk)
                }
                .padding(12)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(AppTheme.stroke, lineWidth: 1)
                )
            }
            .buttonStyle(ScaleButtonStyle())

            if let locationMessage {
                Text(locationMessage)
                    .font(.caption)
                    .foregroundStyle(AppTheme.coralDeep)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.tertiaryInk)

                TextField("搜索城市，例如 杭州", text: $query)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($searchFocused)

                if isSearching {
                    ProgressView()
                        .scaleEffect(0.65)
                } else if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AppTheme.stroke, lineWidth: 1)
            )

            ScrollView(showsIndicators: false) {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    quickPicks
                } else {
                    searchResults
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .background(AppTheme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .task(id: query) {
            await searchIfNeeded()
        }
    }

    private var quickPicks: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("常用城市")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.tertiaryInk)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(City.quickPicks) { city in
                    Button {
                        select(city)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(city.name)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.ink)
                            Text(city.regionText.isEmpty ? "常用" : city.regionText)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(AppTheme.secondaryInk)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(AppTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    isSelected(city) ? AppTheme.sage : AppTheme.stroke,
                                    lineWidth: isSelected(city) ? 1.5 : 1
                                )
                        )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
            }

            Text("也可以直接输入城市名搜索，支持中文和拼音。")
                .font(.caption2)
                .foregroundStyle(AppTheme.tertiaryInk)
                .padding(.top, 2)
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        if let searchMessage {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .semibold))
                Text(searchMessage)
                    .font(.caption)
            }
            .foregroundStyle(AppTheme.secondaryInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 16)
        } else if results.isEmpty && !isSearching {
            Text("输入城市名后会显示搜索结果")
                .font(.caption)
                .foregroundStyle(AppTheme.tertiaryInk)
                .padding(.vertical, 16)
        } else {
            VStack(spacing: 0) {
                ForEach(results) { city in
                    Button {
                        select(city)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(AppTheme.coral)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(city.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AppTheme.ink)
                                Text(city.regionText.isEmpty ? "城市" : city.regionText)
                                    .font(.caption2)
                                    .foregroundStyle(AppTheme.secondaryInk)
                            }

                            Spacer()

                            if isSelected(city) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(AppTheme.sage)
                            }
                        }
                        .padding(.vertical, 11)
                    }
                    .buttonStyle(.plain)

                    if city.id != results.last?.id {
                        Divider()
                            .overlay(AppTheme.stroke)
                    }
                }
            }
        }
    }

    private func select(_ city: City) {
        viewModel.selectCity(city)
        dismiss()
    }

    private func isSelected(_ city: City) -> Bool {
        guard let selected = viewModel.selectedCity else { return false }
        return selected.id == city.id || selected.displayName == city.displayName
    }

    private func searchIfNeeded() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            searchMessage = nil
            isSearching = false
            return
        }

        isSearching = true
        searchMessage = nil

        do {
            try await Task.sleep(nanoseconds: 350_000_000)
            let cities = try await viewModel.searchCities(trimmed)
            guard !Task.isCancelled else { return }
            results = cities
            searchMessage = cities.isEmpty ? "没有找到这个城市，换个名字试试" : nil
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            searchMessage = "搜索失败，请检查网络后重试"
        }

        isSearching = false
    }
}
