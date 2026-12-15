import Foundation

enum TradeError: LocalizedError {
    case invalidQuantity
    case invalidPrice
    case insufficientFunds(available: Double, needed: Double)
    case insufficientShares(available: Double)
    case noPosition

    var errorDescription: String? {
        switch self {
        case .invalidQuantity:
            return "Enter a quantity greater than zero."
        case .invalidPrice:
            return "A live price is not available for this symbol yet."
        case .insufficientFunds(let available, let needed):
            return "Not enough cash. You have \(Fmt.money(available)) and this order needs \(Fmt.money(needed))."
        case .insufficientShares(let available):
            return "You only own \(Fmt.shares(available)) shares."
        case .noPosition:
            return "You do not own this stock."
        }
    }
}

/// Owns the simulated brokerage account: cash, positions, trades, open limit
/// orders and the equity curve. Everything is persisted locally as JSON.
@MainActor
final class PortfolioStore: ObservableObject {
    @Published private(set) var state: PortfolioState
    @Published var alertMessage: String?

    private let storeURL: URL

    init() {
        let fileManager = FileManager.default
        let directory = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        storeURL = directory.appendingPathComponent("daytrader-state.json")

        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-ResetAccountState") {
            // Used by the UI test run so screenshots always start from a clean account.
            state = .fresh()
            return
        }

        if let data = try? Data(contentsOf: storeURL),
           let decoded = try? JSONDecoder().decode(PortfolioState.self, from: data) {
            state = decoded
        } else {
            state = .fresh()
        }
    }

    // MARK: Derived values

    var cash: Double { state.cash }
    var startingCash: Double { state.startingCash }
    var buyingPower: Double { state.cash }

    var positions: [Position] {
        state.positions.values.sorted { $0.marketValue > $1.marketValue }
    }

    var trades: [Trade] {
        state.trades.sorted { $0.date > $1.date }
    }

    var orders: [LimitOrder] {
        state.orders.sorted { $0.createdAt > $1.createdAt }
    }

    var snapshots: [EquitySnapshot] { state.snapshots }

    var equity: Double {
        state.cash + state.positions.values.reduce(0.0) { $0 + $1.marketValue }
    }

    var previousEquity: Double {
        state.cash + state.positions.values.reduce(0.0) { total, position in
            // A position opened today did not own yesterday's close, so its day
            // change starts from what was actually paid.
            let baseline: Double
            if let openedAt = position.openedAt, Calendar.current.isDateInToday(openedAt) {
                baseline = position.averageCost
            } else {
                baseline = state.previousCloses[position.symbol] ?? position.averageCost
            }
            return total + position.shares * baseline
        }
    }

    var dayChange: Double { equity - previousEquity }
    var dayChangePercent: Double { previousEquity > 0 ? (dayChange / previousEquity) * 100 : 0 }
    var totalReturn: Double { equity - state.startingCash }
    var totalReturnPercent: Double { state.startingCash > 0 ? (totalReturn / state.startingCash) * 100 : 0 }

    var realizedPnL: Double {
        state.trades.compactMap { $0.realizedPnL }.reduce(0.0, +)
    }

    var investedValue: Double {
        state.positions.values.reduce(0.0) { $0 + $1.marketValue }
    }

    var closedTradeCount: Int {
        state.trades.filter { $0.side == .sell }.count
    }

    var winningTradeCount: Int {
        state.trades.filter { ($0.realizedPnL ?? 0) > 0 }.count
    }

    func position(for symbol: String) -> Position? {
        state.positions[symbol.uppercased()]
    }

    func sharesOwned(_ symbol: String) -> Double {
        state.positions[symbol.uppercased()]?.shares ?? 0
    }

    // MARK: Trading

    func buy(symbol: String, shares: Double, price: Double) throws {
        let ticker = symbol.uppercased()
        guard shares > 0, shares.isFinite else { throw TradeError.invalidQuantity }
        guard price > 0, price.isFinite else { throw TradeError.invalidPrice }

        let cost = shares * price
        guard cost <= state.cash + 0.005 else {
            throw TradeError.insufficientFunds(available: state.cash, needed: cost)
        }

        var position = state.positions[ticker]
            ?? Position(symbol: ticker, shares: 0, averageCost: 0, lastPrice: price, openedAt: Date())
        if position.shares <= 0 {
            position.openedAt = Date()
        }
        let newShares = position.shares + shares
        let newCostBasis = position.costBasis + cost
        position.shares = newShares
        position.averageCost = newShares > 0 ? newCostBasis / newShares : 0
        position.lastPrice = price
        state.positions[ticker] = position
        state.cash -= cost

        state.trades.append(Trade(symbol: ticker, side: .buy, shares: shares, price: price))
        persist()
    }

    func sell(symbol: String, shares: Double, price: Double) throws {
        let ticker = symbol.uppercased()
        guard let position = state.positions[ticker] else { throw TradeError.noPosition }
        guard shares > 0, shares.isFinite else { throw TradeError.invalidQuantity }
        guard price > 0, price.isFinite else { throw TradeError.invalidPrice }
        guard shares <= position.shares + 0.0000001 else {
            throw TradeError.insufficientShares(available: position.shares)
        }

        let proceeds = shares * price
        let realized = (price - position.averageCost) * shares

        var updated = position
        updated.shares = max(0, position.shares - shares)
        updated.lastPrice = price
        if updated.shares <= 0.0000001 {
            state.positions.removeValue(forKey: ticker)
        } else {
            state.positions[ticker] = updated
        }

        state.cash += proceeds
        state.trades.append(Trade(symbol: ticker, side: .sell, shares: shares, price: price, realizedPnL: realized))
        persist()
    }

    // MARK: Limit orders

    func placeLimitOrder(symbol: String, side: Trade.Side, shares: Double, limitPrice: Double) throws {
        let ticker = symbol.uppercased()
        guard shares > 0, shares.isFinite else { throw TradeError.invalidQuantity }
        guard limitPrice > 0, limitPrice.isFinite else { throw TradeError.invalidPrice }

        if side == .buy {
            let estimated = shares * limitPrice
            guard estimated <= state.cash + 0.005 else {
                throw TradeError.insufficientFunds(available: state.cash, needed: estimated)
            }
        } else {
            let owned = sharesOwned(ticker)
            guard shares <= owned + 0.0000001 else {
                throw TradeError.insufficientShares(available: owned)
            }
        }

        state.orders.append(LimitOrder(symbol: ticker, side: side, shares: shares, limitPrice: limitPrice))
        persist()
    }

    func cancelOrder(_ id: UUID) {
        state.orders.removeAll { $0.id == id }
        persist()
    }

    /// Fills any resting limit order the market has traded through.
    func evaluateOrders(quotes: [String: Quote]) {
        guard !state.orders.isEmpty else { return }

        var remaining: [LimitOrder] = []
        var messages: [String] = []

        for order in state.orders {
            guard let quote = quotes[order.symbol], quote.price > 0 else {
                remaining.append(order)
                continue
            }

            let triggered = order.side == .buy ? quote.price <= order.limitPrice : quote.price >= order.limitPrice
            guard triggered else {
                remaining.append(order)
                continue
            }

            do {
                if order.side == .buy {
                    try buy(symbol: order.symbol, shares: order.shares, price: quote.price)
                    messages.append("Limit order filled: bought \(Fmt.shares(order.shares)) \(order.symbol) at \(Fmt.money(quote.price)).")
                } else {
                    try sell(symbol: order.symbol, shares: order.shares, price: quote.price)
                    messages.append("Limit order filled: sold \(Fmt.shares(order.shares)) \(order.symbol) at \(Fmt.money(quote.price)).")
                }
            } catch {
                messages.append("Limit order on \(order.symbol) cancelled: \(error.localizedDescription)")
            }
        }

        if remaining.count != state.orders.count {
            state.orders = remaining
            persist()
        }
        if !messages.isEmpty {
            alertMessage = messages.joined(separator: "\n")
        }
    }

    // MARK: Market sync

    func applyQuotes(_ quotes: [String: Quote]) {
        var changed = false

        for (symbol, quote) in quotes where quote.price > 0 {
            if let existing = state.previousCloses[symbol], abs(existing - quote.previousClose) < 0.0000001 {
                // unchanged
            } else {
                state.previousCloses[symbol] = quote.previousClose
                changed = true
            }

            if var position = state.positions[symbol], abs(position.lastPrice - quote.price) > 0.0000001 {
                position.lastPrice = quote.price
                state.positions[symbol] = position
                changed = true
            }
        }

        if changed {
            persist()
        }
    }

    func recordSnapshot() {
        let now = Date()
        let value = equity

        if let last = state.snapshots.last, state.snapshots.count > 2 {
            let elapsed = now.timeIntervalSince(last.date)
            if elapsed < 60 {
                state.snapshots[state.snapshots.count - 1] = EquitySnapshot(id: last.id, date: last.date, equity: value)
                persist()
                return
            }
            if elapsed < 300, abs(last.equity - value) < 0.01 {
                return
            }
        }

        state.snapshots.append(EquitySnapshot(date: now, equity: value))
        if state.snapshots.count > 1200 {
            state.snapshots.removeFirst(state.snapshots.count - 1200)
        }
        persist()
    }

    // MARK: Account lifecycle

    func reset() {
        state = .fresh(startingCash: state.startingCash)
        persist()
    }

    // MARK: Persistence

    private func persist() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(state)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            // Persistence is best effort; the in-memory account stays usable.
        }
    }
}
