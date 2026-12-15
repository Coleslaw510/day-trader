import SwiftUI

struct MarketsView: View {
    @EnvironmentObject private var portfolio: PortfolioStore
    @EnvironmentObject private var market: MarketStore

    @State private var query = ""
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    watchlistSection
                    popularSection
                } else {
                    resultsSection
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Markets")
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search ticker or company"
            )
            .onChange(of: query) { _, newValue in
                scheduleSearch(newValue)
            }
            .navigationDestination(for: String.self) { symbol in
                SymbolDetailView(symbol: symbol)
            }
            .refreshable {
                await MarketSync.refresh(portfolio: portfolio, market: market)
            }
        }
    }

    // MARK: Sections

    private var watchlistSection: some View {
        Section {
            if market.watchlist.isEmpty {
                Text("Your watchlist is empty. Search for a ticker to add it.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(market.watchlist, id: \.self) { symbol in
                    NavigationLink(value: symbol) {
                        SymbolRow(
                            symbol: symbol,
                            name: market.displayName(for: symbol),
                            quote: market.quote(for: symbol)
                        )
                    }
                    .listRowBackground(Theme.surface.opacity(0.55))
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            market.toggleWatchlist(symbol)
                        } label: {
                            Label("Remove", systemImage: "star.slash")
                        }
                    }
                }
            }
        } header: {
            Text("Watchlist").sectionLabel()
        }
    }

    private var popularSection: some View {
        Section {
            ForEach(popularEntries, id: \.self) { symbol in
                NavigationLink(value: symbol) {
                    SymbolRow(
                        symbol: symbol,
                        name: market.displayName(for: symbol),
                        quote: market.quote(for: symbol)
                    )
                }
                .listRowBackground(Theme.surface.opacity(0.55))
                .swipeActions(edge: .leading) {
                    Button {
                        market.addToWatchlist(symbol)
                    } label: {
                        Label("Watch", systemImage: "star")
                    }
                    .tint(Theme.accent)
                }
            }
        } header: {
            Text("Popular").sectionLabel()
        }
    }

    private var resultsSection: some View {
        Section {
            if market.isSearching && market.searchResults.isEmpty {
                HStack(spacing: 8) {
                    ProgressView().tint(Theme.textSecondary)
                    Text("Searching…")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Color.clear)
            } else if market.searchResults.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No matches for “\(query)”")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Try a ticker like AAPL, or a company name like Apple.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.vertical, 6)
                .listRowBackground(Color.clear)
            } else {
                ForEach(market.searchResults) { result in
                    NavigationLink(value: result.symbol) {
                        resultRow(result)
                    }
                    .listRowBackground(Theme.surface.opacity(0.55))
                }
            }

            if let message = market.searchError {
                Text(message)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                    .listRowBackground(Color.clear)
            }
        } header: {
            Text("Results").sectionLabel()
        }
    }

    private func resultRow(_ result: SymbolSearchResult) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(result.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    if !result.exchange.isEmpty {
                        Text(result.exchange)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Theme.surfaceRaised))
                    }
                }
                Text(result.name)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if let quote = market.quote(for: result.symbol) {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(Fmt.money(quote.price))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textPrimary)
                    Text(Fmt.signedPercent(quote.changePercent))
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.changeColor(quote.change))
                }
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private var popularEntries: [String] {
        SymbolCatalog.popularSymbols
            .filter { !market.isWatched($0) }
            .prefix(12)
            .map { $0 }
    }

    // MARK: Search

    private func scheduleSearch(_ value: String) {
        searchTask?.cancel()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            market.clearSearch()
            return
        }
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            if Task.isCancelled { return }
            await market.search(trimmed)
        }
    }
}
