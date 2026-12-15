import Foundation

// MARK: - Market data

struct PricePoint: Codable, Equatable, Identifiable {
    var date: Date
    var close: Double
    var id: Date { date }
}

struct Quote: Equatable {
    var symbol: String
    var name: String?
    var currency: String
    var price: Double
    var previousClose: Double
    var dayHigh: Double?
    var dayLow: Double?
    var volume: Double?
    var weekHigh52: Double?
    var weekLow52: Double?
    var marketTime: Date?
    var intraday: [PricePoint]

    var change: Double { price - previousClose }
    var changePercent: Double { previousClose > 0 ? (change / previousClose) * 100 : 0 }
    var isUp: Bool { change >= 0 }
}

// MARK: - Account

struct Position: Codable, Identifiable, Equatable {
    var symbol: String
    var shares: Double
    var averageCost: Double
    var lastPrice: Double
    /// When the position was first opened. Optional so older saved state still decodes.
    var openedAt: Date?

    var id: String { symbol }
    var costBasis: Double { shares * averageCost }
    var marketValue: Double { shares * lastPrice }
    var unrealizedPnL: Double { marketValue - costBasis }
    var unrealizedPercent: Double { costBasis > 0 ? (unrealizedPnL / costBasis) * 100 : 0 }
    var isUp: Bool { unrealizedPnL >= 0 }
}

struct Trade: Codable, Identifiable, Equatable {
    enum Side: String, Codable, Hashable {
        case buy
        case sell
    }

    var id: UUID = UUID()
    var symbol: String
    var side: Side
    var shares: Double
    var price: Double
    var date: Date = Date()
    var realizedPnL: Double? = nil

    var value: Double { shares * price }
}

struct LimitOrder: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var symbol: String
    var side: Trade.Side
    var shares: Double
    var limitPrice: Double
    var createdAt: Date = Date()

    var estimatedValue: Double { shares * limitPrice }
}

struct EquitySnapshot: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var date: Date
    var equity: Double
}

struct PortfolioState: Codable {
    var startingCash: Double
    var cash: Double
    var positions: [String: Position]
    var trades: [Trade]
    var orders: [LimitOrder]
    var snapshots: [EquitySnapshot]
    var previousCloses: [String: Double]
    var createdAt: Date

    static func fresh(startingCash: Double = 100_000) -> PortfolioState {
        let now = Date()
        return PortfolioState(
            startingCash: startingCash,
            cash: startingCash,
            positions: [:],
            trades: [],
            orders: [],
            snapshots: [EquitySnapshot(date: now, equity: startingCash)],
            previousCloses: [:],
            createdAt: now
        )
    }
}
