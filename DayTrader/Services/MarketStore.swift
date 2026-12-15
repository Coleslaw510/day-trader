import Foundation

@MainActor
final class MarketStore: ObservableObject {
    static let defaultWatchlist = ["AAPL", "MSFT", "NVDA", "TSLA", "AMZN", "GOOGL", "META", "SPY", "AMD", "NFLX"]

    @Published private(set) var quotes: [String: Quote] = [:]
    @Published private(set) var watchlist: [String]
    @Published private(set) var names: [String: String]
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastError: String?
    @Published var searchResults: [SymbolSearchResult] = []
    @Published var isSearching = false
    @Published var searchError: String?

    private let service = MarketDataService.shared
    private let defaults = UserDefaults.standard

    init() {
        if let stored = defaults.stringArray(forKey: "dt.watchlist"), !stored.isEmpty {
            watchlist = stored
        } else {
            watchlist = MarketStore.defaultWatchlist
        }
        names = (defaults.dictionary(forKey: "dt.names") as? [String: String]) ?? [:]
    }

    // MARK: Lookups

    func quote(for symbol: String) -> Quote? {
        quotes[symbol.uppercased()]
    }

    func displayName(for symbol: String) -> String {
        let ticker = symbol.uppercased()
        if let name = names[ticker], !name.isEmpty { return name }
        if let name = SymbolCatalog.name(for: ticker) { return name }
        return ticker
    }

    func sector(for symbol: String) -> String {
        SymbolCatalog.sector(for: symbol.uppercased()) ?? "Equity"
    }

    func isWatched(_ symbol: String) -> Bool {
        watchlist.contains(symbol.uppercased())
    }

    func sparkline(for symbol: String) -> [Double] {
        quote(for: symbol)?.intraday.map { $0.close } ?? []
    }

    // MARK: Watchlist

    func toggleWatchlist(_ symbol: String) {
        let ticker = symbol.uppercased()
        if let index = watchlist.firstIndex(of: ticker) {
            watchlist.remove(at: index)
        } else {
            watchlist.append(ticker)
        }
        defaults.set(watchlist, forKey: "dt.watchlist")
    }

    func addToWatchlist(_ symbol: String) {
        let ticker = symbol.uppercased()
        guard !watchlist.contains(ticker) else { return }
        watchlist.append(ticker)
        defaults.set(watchlist, forKey: "dt.watchlist")
    }

    // MARK: Refresh

    func refresh(symbols: [String]) async {
        let unique = Array(Set(symbols.map { $0.uppercased() })).sorted()
        guard !unique.isEmpty else { return }
        guard !isRefreshing else { return }

        isRefreshing = true
        let result = await service.quotes(for: unique)
        isRefreshing = false

        guard !result.isEmpty else {
            lastError = "Prices unavailable"
            return
        }
        lastError = nil

        quotes.merge(result) { _, new in new }

        var namesChanged = false
        for (symbol, quote) in result {
            if let name = quote.name, !name.isEmpty, names[symbol] != name {
                names[symbol] = name
                namesChanged = true
            }
        }
        if namesChanged {
            defaults.set(names, forKey: "dt.names")
        }
        lastUpdated = Date()
    }

    // MARK: Search

    func search(_ query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchResults = []
            searchError = nil
            return
        }

        isSearching = true
        defer { isSearching = false }

        do {
            let results = try await service.search(trimmed)
            if Task.isCancelled { return }
            searchResults = results
            searchError = nil
        } catch {
            if Task.isCancelled { return }
            searchResults = SymbolCatalog.search(trimmed)
            searchError = error.localizedDescription
        }
    }

    func clearSearch() {
        searchResults = []
        searchError = nil
    }
}
