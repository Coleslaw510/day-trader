import Foundation

/// A small offline catalog of widely traded tickers. It gives the app a useful
/// "Popular" list and a search fallback when the live search endpoint is slow
/// or rate limited. Any valid ticker can still be traded by typing it directly.
enum SymbolCatalog {
    struct Entry {
        let symbol: String
        let name: String
        let sector: String
    }

    static let popular: [Entry] = [
        Entry(symbol: "AAPL", name: "Apple Inc.", sector: "Technology"),
        Entry(symbol: "MSFT", name: "Microsoft Corp.", sector: "Technology"),
        Entry(symbol: "NVDA", name: "NVIDIA Corp.", sector: "Semiconductors"),
        Entry(symbol: "GOOGL", name: "Alphabet Inc.", sector: "Communication Services"),
        Entry(symbol: "AMZN", name: "Amazon.com Inc.", sector: "Consumer Discretionary"),
        Entry(symbol: "META", name: "Meta Platforms Inc.", sector: "Communication Services"),
        Entry(symbol: "TSLA", name: "Tesla Inc.", sector: "Automotive"),
        Entry(symbol: "AVGO", name: "Broadcom Inc.", sector: "Semiconductors"),
        Entry(symbol: "BRK-B", name: "Berkshire Hathaway", sector: "Financials"),
        Entry(symbol: "JPM", name: "JPMorgan Chase & Co.", sector: "Financials"),
        Entry(symbol: "V", name: "Visa Inc.", sector: "Financials"),
        Entry(symbol: "MA", name: "Mastercard Inc.", sector: "Financials"),
        Entry(symbol: "UNH", name: "UnitedHealth Group", sector: "Health Care"),
        Entry(symbol: "LLY", name: "Eli Lilly & Co.", sector: "Health Care"),
        Entry(symbol: "JNJ", name: "Johnson & Johnson", sector: "Health Care"),
        Entry(symbol: "XOM", name: "Exxon Mobil Corp.", sector: "Energy"),
        Entry(symbol: "CVX", name: "Chevron Corp.", sector: "Energy"),
        Entry(symbol: "WMT", name: "Walmart Inc.", sector: "Consumer Staples"),
        Entry(symbol: "COST", name: "Costco Wholesale", sector: "Consumer Staples"),
        Entry(symbol: "PG", name: "Procter & Gamble", sector: "Consumer Staples"),
        Entry(symbol: "KO", name: "Coca-Cola Co.", sector: "Consumer Staples"),
        Entry(symbol: "PEP", name: "PepsiCo Inc.", sector: "Consumer Staples"),
        Entry(symbol: "MCD", name: "McDonald's Corp.", sector: "Consumer Discretionary"),
        Entry(symbol: "NKE", name: "Nike Inc.", sector: "Consumer Discretionary"),
        Entry(symbol: "SBUX", name: "Starbucks Corp.", sector: "Consumer Discretionary"),
        Entry(symbol: "HD", name: "Home Depot Inc.", sector: "Consumer Discretionary"),
        Entry(symbol: "DIS", name: "Walt Disney Co.", sector: "Communication Services"),
        Entry(symbol: "NFLX", name: "Netflix Inc.", sector: "Communication Services"),
        Entry(symbol: "AMD", name: "Advanced Micro Devices", sector: "Semiconductors"),
        Entry(symbol: "INTC", name: "Intel Corp.", sector: "Semiconductors"),
        Entry(symbol: "MU", name: "Micron Technology", sector: "Semiconductors"),
        Entry(symbol: "TSM", name: "Taiwan Semiconductor", sector: "Semiconductors"),
        Entry(symbol: "ORCL", name: "Oracle Corp.", sector: "Technology"),
        Entry(symbol: "CRM", name: "Salesforce Inc.", sector: "Technology"),
        Entry(symbol: "ADBE", name: "Adobe Inc.", sector: "Technology"),
        Entry(symbol: "PLTR", name: "Palantir Technologies", sector: "Technology"),
        Entry(symbol: "SHOP", name: "Shopify Inc.", sector: "Technology"),
        Entry(symbol: "UBER", name: "Uber Technologies", sector: "Industrials"),
        Entry(symbol: "LYFT", name: "Lyft Inc.", sector: "Industrials"),
        Entry(symbol: "BA", name: "Boeing Co.", sector: "Industrials"),
        Entry(symbol: "CAT", name: "Caterpillar Inc.", sector: "Industrials"),
        Entry(symbol: "GE", name: "GE Aerospace", sector: "Industrials"),
        Entry(symbol: "F", name: "Ford Motor Co.", sector: "Automotive"),
        Entry(symbol: "GM", name: "General Motors Co.", sector: "Automotive"),
        Entry(symbol: "RIVN", name: "Rivian Automotive", sector: "Automotive"),
        Entry(symbol: "COIN", name: "Coinbase Global", sector: "Financials"),
        Entry(symbol: "SOFI", name: "SoFi Technologies", sector: "Financials"),
        Entry(symbol: "PYPL", name: "PayPal Holdings", sector: "Financials"),
        Entry(symbol: "BAC", name: "Bank of America", sector: "Financials"),
        Entry(symbol: "GS", name: "Goldman Sachs Group", sector: "Financials"),
        Entry(symbol: "SPY", name: "SPDR S&P 500 ETF", sector: "Index ETF"),
        Entry(symbol: "QQQ", name: "Invesco QQQ Trust", sector: "Index ETF"),
        Entry(symbol: "DIA", name: "SPDR Dow Jones ETF", sector: "Index ETF"),
        Entry(symbol: "IWM", name: "iShares Russell 2000 ETF", sector: "Index ETF"),
        Entry(symbol: "VTI", name: "Vanguard Total Market ETF", sector: "Index ETF"),
        Entry(symbol: "VOO", name: "Vanguard S&P 500 ETF", sector: "Index ETF"),
        Entry(symbol: "ARKK", name: "ARK Innovation ETF", sector: "Index ETF"),
        Entry(symbol: "GLD", name: "SPDR Gold Shares", sector: "Commodities"),
        Entry(symbol: "SLV", name: "iShares Silver Trust", sector: "Commodities"),
        Entry(symbol: "USO", name: "United States Oil Fund", sector: "Commodities"),
        Entry(symbol: "TLT", name: "iShares 20+ Year Treasury", sector: "Bonds"),
        Entry(symbol: "T", name: "AT&T Inc.", sector: "Communication Services"),
        Entry(symbol: "VZ", name: "Verizon Communications", sector: "Communication Services"),
        Entry(symbol: "PFE", name: "Pfizer Inc.", sector: "Health Care"),
        Entry(symbol: "MRK", name: "Merck & Co.", sector: "Health Care"),
        Entry(symbol: "ABBV", name: "AbbVie Inc.", sector: "Health Care"),
        Entry(symbol: "MRNA", name: "Moderna Inc.", sector: "Health Care"),
        Entry(symbol: "GME", name: "GameStop Corp.", sector: "Consumer Discretionary"),
        Entry(symbol: "AMC", name: "AMC Entertainment", sector: "Communication Services")
    ]

    static func name(for symbol: String) -> String? {
        let upper = symbol.uppercased()
        return popular.first { $0.symbol == upper }?.name
    }

    static func sector(for symbol: String) -> String? {
        let upper = symbol.uppercased()
        return popular.first { $0.symbol == upper }?.sector
    }

    static func search(_ query: String) -> [SymbolSearchResult] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !needle.isEmpty else { return [] }
        return popular
            .filter { $0.symbol.hasPrefix(needle) || $0.name.uppercased().contains(needle) }
            .map { SymbolSearchResult(symbol: $0.symbol, name: $0.name, exchange: "US", kind: "EQUITY") }
    }

    static var popularSymbols: [String] {
        popular.map { $0.symbol }
    }
}
