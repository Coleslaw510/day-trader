import XCTest
@testable import DayTrader

@MainActor
final class LedgerTests: XCTestCase {

    private func makeStore() -> PortfolioStore {
        let store = PortfolioStore()
        store.reset()
        return store
    }

    func testBuyReducesCashAndOpensPosition() throws {
        let store = makeStore()
        try store.buy(symbol: "AAPL", shares: 10, price: 100)

        XCTAssertEqual(store.cash, 99_000, accuracy: 0.001)
        let position = try XCTUnwrap(store.position(for: "AAPL"))
        XCTAssertEqual(position.shares, 10, accuracy: 0.0001)
        XCTAssertEqual(position.averageCost, 100, accuracy: 0.0001)
        XCTAssertEqual(store.trades.count, 1)
        XCTAssertNil(store.trades.first?.realizedPnL)
    }

    func testSecondBuyBlendsAverageCost() throws {
        let store = makeStore()
        try store.buy(symbol: "MSFT", shares: 10, price: 100)
        try store.buy(symbol: "MSFT", shares: 10, price: 200)

        let position = try XCTUnwrap(store.position(for: "MSFT"))
        XCTAssertEqual(position.shares, 20, accuracy: 0.0001)
        XCTAssertEqual(position.averageCost, 150, accuracy: 0.0001)
        XCTAssertEqual(store.cash, 97_000, accuracy: 0.001)
    }

    func testPartialSellRealizesProfitAndKeepsCostBasis() throws {
        let store = makeStore()
        try store.buy(symbol: "NVDA", shares: 4, price: 50)
        try store.sell(symbol: "NVDA", shares: 2, price: 75)

        XCTAssertEqual(store.cash, 99_950, accuracy: 0.001)
        let position = try XCTUnwrap(store.position(for: "NVDA"))
        XCTAssertEqual(position.shares, 2, accuracy: 0.0001)
        XCTAssertEqual(position.averageCost, 50, accuracy: 0.0001)
        XCTAssertEqual(store.realizedPnL, 50, accuracy: 0.001)
    }

    func testSellingEverythingClosesPosition() throws {
        let store = makeStore()
        try store.buy(symbol: "TSLA", shares: 3, price: 200)
        try store.sell(symbol: "TSLA", shares: 3, price: 150)

        XCTAssertNil(store.position(for: "TSLA"))
        XCTAssertEqual(store.cash, 99_850, accuracy: 0.001)
        XCTAssertEqual(store.realizedPnL, -150, accuracy: 0.001)
    }

    func testOverspendingIsRejected() throws {
        let store = makeStore()
        XCTAssertThrowsError(try store.buy(symbol: "SPY", shares: 10_000, price: 500)) { error in
            guard case TradeError.insufficientFunds = error else {
                return XCTFail("Expected insufficientFunds, got \(error)")
            }
        }
        XCTAssertEqual(store.cash, store.startingCash, accuracy: 0.001)
        XCTAssertTrue(store.positions.isEmpty)
    }

    func testOversellingIsRejected() throws {
        let store = makeStore()
        try store.buy(symbol: "AMD", shares: 5, price: 100)
        XCTAssertThrowsError(try store.sell(symbol: "AMD", shares: 6, price: 100)) { error in
            guard case TradeError.insufficientShares = error else {
                return XCTFail("Expected insufficientShares, got \(error)")
            }
        }
        XCTAssertEqual(try XCTUnwrap(store.position(for: "AMD")).shares, 5, accuracy: 0.0001)
    }

    func testLimitBuyFillsWhenPriceCrosses() throws {
        let store = makeStore()
        try store.placeLimitOrder(symbol: "AAPL", side: .buy, shares: 2, limitPrice: 100)
        XCTAssertEqual(store.orders.count, 1)

        store.evaluateOrders(quotes: ["AAPL": makeQuote(symbol: "AAPL", price: 105, previousClose: 104)])
        XCTAssertEqual(store.orders.count, 1, "Should not fill above the limit")

        store.evaluateOrders(quotes: ["AAPL": makeQuote(symbol: "AAPL", price: 99, previousClose: 104)])
        XCTAssertTrue(store.orders.isEmpty)
        XCTAssertEqual(try XCTUnwrap(store.position(for: "AAPL")).shares, 2, accuracy: 0.0001)
        XCTAssertEqual(store.cash, 99_802, accuracy: 0.001)
    }

    func testLimitSellFillsWhenPriceRises() throws {
        let store = makeStore()
        try store.buy(symbol: "META", shares: 2, price: 100)
        try store.placeLimitOrder(symbol: "META", side: .sell, shares: 2, limitPrice: 120)

        store.evaluateOrders(quotes: ["META": makeQuote(symbol: "META", price: 121, previousClose: 118)])
        XCTAssertTrue(store.orders.isEmpty)
        XCTAssertNil(store.position(for: "META"))
        XCTAssertEqual(store.realizedPnL, 42, accuracy: 0.001)
    }

    func testEquityAndDayChangeTrackQuotes() throws {
        let store = makeStore()
        try store.buy(symbol: "AAPL", shares: 10, price: 100)
        store.applyQuotes(["AAPL": makeQuote(symbol: "AAPL", price: 110, previousClose: 105)])

        XCTAssertEqual(store.equity, 100_100, accuracy: 0.001)
        XCTAssertEqual(store.dayChange, 100, accuracy: 0.001, "A position opened today is measured from what was paid")
        XCTAssertEqual(store.position(for: "AAPL")?.unrealizedPnL ?? 0, 100, accuracy: 0.001)
    }

    func testResetRestoresStartingCash() throws {
        let store = makeStore()
        try store.buy(symbol: "AAPL", shares: 1, price: 100)
        try store.placeLimitOrder(symbol: "MSFT", side: .buy, shares: 1, limitPrice: 10)
        store.reset()

        XCTAssertEqual(store.cash, store.startingCash, accuracy: 0.001)
        XCTAssertTrue(store.positions.isEmpty)
        XCTAssertTrue(store.trades.isEmpty)
        XCTAssertTrue(store.orders.isEmpty)
    }

    // MARK: Chart decoding

    func testChartFixtureDecodes() throws {
        let bundle = Bundle(for: LedgerTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "aapl_intraday", withExtension: "json"))
        let data = try Data(contentsOf: url)

        let chart = try MarketDataService.shared.parseChartData(data, symbolFallback: "AAPL")
        XCTAssertEqual(chart.meta.symbol, "AAPL")
        XCTAssertGreaterThan(chart.points.count, 10)
        XCTAssertGreaterThan(try XCTUnwrap(chart.meta.price), 0)
        XCTAssertGreaterThan(try XCTUnwrap(chart.meta.previousClose), 0)
        XCTAssertTrue(chart.points.allSatisfy { $0.close > 0 })
    }

    func testUnknownSymbolPayloadThrows() {
        let payload = #"{"chart":{"result":null,"error":{"code":"Not Found","description":"No data found, symbol may be delisted"}}}"#
        let data = Data(payload.utf8)
        XCTAssertThrowsError(try MarketDataService.shared.parseChartData(data, symbolFallback: "NOPE123"))
    }

    // MARK: Live feed (skipped when the network is unavailable)

    func testLiveQuoteIfNetworkAvailable() async throws {
        do {
            let quote = try await MarketDataService.shared.quote(for: "AAPL")
            XCTAssertEqual(quote.symbol, "AAPL")
            XCTAssertGreaterThan(quote.price, 0)
            XCTAssertGreaterThan(quote.previousClose, 0)
        } catch {
            throw XCTSkip("Live market feed unavailable: \(error.localizedDescription)")
        }
    }

    // MARK: Helpers

    private func makeQuote(symbol: String, price: Double, previousClose: Double) -> Quote {
        Quote(
            symbol: symbol,
            name: symbol,
            currency: "USD",
            price: price,
            previousClose: previousClose,
            dayHigh: price,
            dayLow: price,
            volume: 1_000,
            weekHigh52: price * 1.5,
            weekLow52: price * 0.5,
            marketTime: Date(),
            intraday: []
        )
    }
}
