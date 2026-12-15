import Foundation

// MARK: - Public value types

struct SymbolSearchResult: Identifiable, Hashable {
    let symbol: String
    let name: String
    let exchange: String
    let kind: String

    var id: String { symbol }
}

struct ChartMeta {
    var symbol: String
    var name: String?
    var currency: String
    var price: Double?
    var previousClose: Double?
    var dayHigh: Double?
    var dayLow: Double?
    var volume: Double?
    var weekHigh52: Double?
    var weekLow52: Double?
    var marketTime: Date?
    var exchange: String?
}

struct ChartData {
    var meta: ChartMeta
    var points: [PricePoint]
}

enum MarketDataError: LocalizedError {
    case invalidSymbol(String)
    case http(Int)
    case decoding(String)
    case offline

    var errorDescription: String? {
        switch self {
        case .invalidSymbol(let symbol):
            return "No market data for \"\(symbol)\". Check the ticker and try again."
        case .http(let code):
            if code == 429 {
                return "Market data is rate limited right now. Try again in a moment."
            }
            if code == 404 {
                return "That ticker could not be found."
            }
            return "Market data request failed (HTTP \(code))."
        case .decoding(let message):
            return message
        case .offline:
            return "Can't reach the market data feed. Check your connection."
        }
    }
}

// MARK: - Service

/// Talks to the public Yahoo Finance chart/search endpoints. No API key, no
/// account, and nothing but a ticker symbol leaves the device.
final class MarketDataService: @unchecked Sendable {
    static let shared = MarketDataService()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 20
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    // MARK: Networking

    private func request(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw MarketDataError.offline
        }

        guard let http = response as? HTTPURLResponse else {
            throw MarketDataError.decoding("Unexpected response from the market feed.")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw MarketDataError.http(http.statusCode)
        }
        return data
    }

    // MARK: Chart / quote

    func chart(symbol: String, range: String, interval: String) async throws -> ChartData {
        let trimmed = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?interval=\(interval)&range=\(range)&includePrePost=false") else {
            throw MarketDataError.invalidSymbol(symbol)
        }

        let data = try await request(url)

        return try parseChartData(data, symbolFallback: trimmed)
    }

    /// Decodes a raw chart payload. Exposed for tests so the response shape can
    /// be verified against a captured fixture without hitting the network.
    func parseChartData(_ data: Data, symbolFallback: String) throws -> ChartData {
        let envelope: ChartEnvelope
        do {
            envelope = try JSONDecoder().decode(ChartEnvelope.self, from: data)
        } catch {
            throw MarketDataError.decoding("Could not read market data for \(symbolFallback).")
        }

        if let apiError = envelope.chart.error, let description = apiError.description {
            throw MarketDataError.decoding(description)
        }
        guard let result = envelope.chart.result?.first else {
            throw MarketDataError.invalidSymbol(symbolFallback)
        }

        let meta = result.meta
        var points: [PricePoint] = []
        if let timestamps = result.timestamp,
           let closes = result.indicators?.quote?.first?.close {
            let count = min(timestamps.count, closes.count)
            var index = 0
            while index < count {
                if let close = closes[index], close.isFinite, close > 0 {
                    points.append(PricePoint(date: Date(timeIntervalSince1970: timestamps[index]), close: close))
                }
                index += 1
            }
        }

        let chartMeta = ChartMeta(
            symbol: meta.symbol ?? symbolFallback,
            name: meta.shortName ?? meta.longName,
            currency: meta.currency ?? "USD",
            price: meta.regularMarketPrice ?? points.last?.close,
            previousClose: meta.chartPreviousClose ?? meta.previousClose ?? points.first?.close,
            dayHigh: meta.regularMarketDayHigh,
            dayLow: meta.regularMarketDayLow,
            volume: meta.regularMarketVolume,
            weekHigh52: meta.fiftyTwoWeekHigh,
            weekLow52: meta.fiftyTwoWeekLow,
            marketTime: meta.regularMarketTime.map { Date(timeIntervalSince1970: $0) },
            exchange: meta.fullExchangeName ?? meta.exchangeName
        )

        return ChartData(meta: chartMeta, points: points)
    }

    func quote(for symbol: String) async throws -> Quote {
        let data = try await chart(symbol: symbol, range: "1d", interval: "5m")
        let meta = data.meta
        let price = meta.price ?? data.points.last?.close ?? 0
        let previous = meta.previousClose ?? data.points.first?.close ?? price

        return Quote(
            symbol: meta.symbol,
            name: meta.name,
            currency: meta.currency,
            price: price,
            previousClose: previous,
            dayHigh: meta.dayHigh,
            dayLow: meta.dayLow,
            volume: meta.volume,
            weekHigh52: meta.weekHigh52,
            weekLow52: meta.weekLow52,
            marketTime: meta.marketTime,
            intraday: data.points
        )
    }

    /// Fetches several quotes concurrently. Symbols that fail are simply omitted
    /// so one bad ticker never blocks the whole refresh.
    func quotes(for symbols: [String]) async -> [String: Quote] {
        let unique = Array(Set(symbols.map { $0.uppercased() })).sorted()
        guard !unique.isEmpty else { return [:] }

        let limited = Array(unique.prefix(60))
        return await withTaskGroup(of: (String, Quote?).self) { group in
            for symbol in limited {
                group.addTask {
                    let quote = try? await self.quote(for: symbol)
                    return (symbol, quote)
                }
            }

            var results: [String: Quote] = [:]
            for await (symbol, quote) in group {
                if let quote, quote.price > 0 {
                    results[symbol] = quote
                }
            }
            return results
        }
    }

    // MARK: Search

    func search(_ query: String) async throws -> [SymbolSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v1/finance/search?q=\(encoded)&quotesCount=20&newsCount=0&enableFuzzyQuery=false&quotesQueryId=tss_match_phrase_query") else {
            return []
        }

        let data = try await request(url)
        guard let envelope = try? JSONDecoder().decode(SearchEnvelope.self, from: data),
              let items = envelope.quotes else {
            return SymbolCatalog.search(trimmed)
        }

        let allowed: Set<String> = ["EQUITY", "ETF", "INDEX", "MUTUALFUND"]
        var results: [SymbolSearchResult] = []
        for item in items {
            guard let symbol = item.symbol, !symbol.isEmpty else { continue }
            let kind = item.quoteType ?? "EQUITY"
            guard allowed.contains(kind) else { continue }
            let name = item.longname ?? item.shortname ?? symbol
            let exchange = item.exchDisp ?? item.exchange ?? ""
            results.append(SymbolSearchResult(symbol: symbol, name: name, exchange: exchange, kind: kind))
        }

        return results.isEmpty ? SymbolCatalog.search(trimmed) : results
    }
}

// MARK: - Decoding

private struct ChartEnvelope: Decodable {
    struct Payload: Decodable {
        struct Result: Decodable {
            struct Meta: Decodable {
                var currency: String?
                var symbol: String?
                var shortName: String?
                var longName: String?
                var exchangeName: String?
                var fullExchangeName: String?
                var regularMarketPrice: Double?
                var regularMarketTime: Double?
                var regularMarketDayHigh: Double?
                var regularMarketDayLow: Double?
                var regularMarketVolume: Double?
                var fiftyTwoWeekHigh: Double?
                var fiftyTwoWeekLow: Double?
                var chartPreviousClose: Double?
                var previousClose: Double?
            }

            struct Indicators: Decodable {
                struct Series: Decodable {
                    var close: [Double?]?
                }
                var quote: [Series]?
            }

            var meta: Meta
            var timestamp: [Double]?
            var indicators: Indicators?
        }

        struct ErrorInfo: Decodable {
            var code: String?
            var description: String?
        }

        var result: [Result]?
        var error: ErrorInfo?
    }

    var chart: Payload
}

private struct SearchEnvelope: Decodable {
    struct Item: Decodable {
        var symbol: String?
        var shortname: String?
        var longname: String?
        var quoteType: String?
        var exchange: String?
        var exchDisp: String?
    }

    var quotes: [Item]?
}
