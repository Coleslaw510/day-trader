import Foundation

/// One refresh pass: fetch live quotes for everything the user cares about,
/// then push those prices into the portfolio and settle any limit orders.
@MainActor
enum MarketSync {
    static func refresh(portfolio: PortfolioStore, market: MarketStore) async {
        var symbols = Set(market.watchlist)
        symbols.formUnion(portfolio.positions.map { $0.symbol })
        symbols.formUnion(portfolio.orders.map { $0.symbol })

        await market.refresh(symbols: Array(symbols))
        portfolio.applyQuotes(market.quotes)
        portfolio.evaluateOrders(quotes: market.quotes)
        portfolio.recordSnapshot()
    }
}
