import SwiftUI

enum ChartRange: String, CaseIterable, Identifiable {
    case oneDay = "1D"
    case fiveDay = "5D"
    case oneMonth = "1M"
    case sixMonth = "6M"
    case oneYear = "1Y"

    var id: String { rawValue }

    var apiRange: String {
        switch self {
        case .oneDay: return "1d"
        case .fiveDay: return "5d"
        case .oneMonth: return "1mo"
        case .sixMonth: return "6mo"
        case .oneYear: return "1y"
        }
    }

    var apiInterval: String {
        switch self {
        case .oneDay: return "5m"
        case .fiveDay: return "15m"
        case .oneMonth: return "1d"
        case .sixMonth: return "1d"
        case .oneYear: return "1d"
        }
    }

    var caption: String {
        switch self {
        case .oneDay: return "Intraday · 5 min candles"
        case .fiveDay: return "Last 5 trading days"
        case .oneMonth: return "Last month · daily closes"
        case .sixMonth: return "Last 6 months · daily closes"
        case .oneYear: return "Last year · daily closes"
        }
    }
}

struct SymbolDetailView: View {
    let symbol: String

    @EnvironmentObject private var market: MarketStore
    @EnvironmentObject private var portfolio: PortfolioStore

    @State private var range: ChartRange = .oneDay
    @State private var points: [PricePoint] = []
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var showTradeSheet = false
    @State private var tradeSide: Trade.Side = .buy
    @State private var toast: String?

    private var quote: Quote? { market.quote(for: symbol) }
    private var heldPosition: Position? { portfolio.position(for: symbol) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                priceHeader
                chartCard
                if let position = heldPosition {
                    positionCard(position)
                }
                statsCard
                aboutCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(symbol)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    market.toggleWatchlist(symbol)
                } label: {
                    Image(systemName: market.isWatched(symbol) ? "star.fill" : "star")
                        .foregroundStyle(market.isWatched(symbol) ? Theme.accent : Theme.textSecondary)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            tradeBar
        }
        .task {
            await market.refresh(symbols: [symbol])
        }
        .task(id: range) {
            await loadChart()
        }
        .overlay(alignment: .top) {
            if let message = toast {
                ToastView(message: message) {
                    toast = nil
                }
            }
        }
        .sheet(isPresented: $showTradeSheet) {
            TradeSheet(symbol: symbol, initialSide: tradeSide) { message in
                toast = message
            }
        }
    }

    // MARK: Header

    private var priceHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(market.displayName(for: symbol))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                Spacer()
                if let time = quote?.marketTime {
                    Text("as of \(Fmt.time(time))")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Text(quote.map { Fmt.money($0.price) } ?? "—")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)

            HStack(spacing: 8) {
                ChangePill(text: Fmt.signedMoney(quote?.change ?? 0), value: quote?.change ?? 0)
                Text("\(Fmt.signedPercent(quote?.changePercent ?? 0)) today")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.changeColor(quote?.change ?? 0))
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Chart

    private var chartCard: some View {
        VStack(spacing: 12) {
            if isLoading && points.isEmpty {
                ProgressView()
                    .tint(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
            } else if let message = errorText {
                VStack(spacing: 10) {
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                    Button("Retry") {
                        Task { await loadChart() }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
            } else {
                PriceChartView(
                    points: points,
                    tint: Theme.changeColor(quote?.change ?? 0)
                )
            }

            rangePicker

            HStack {
                Text(range.caption)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
                if let low = points.map({ $0.close }).min(),
                   let high = points.map({ $0.close }).max() {
                    Text("\(Fmt.money(low)) – \(Fmt.money(high))")
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .card(padding: 14)
    }

    private var rangePicker: some View {
        HStack(spacing: 6) {
            ForEach(ChartRange.allCases) { item in
                Button {
                    range = item
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(range == item ? Theme.textPrimary : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(range == item ? Theme.surfaceRaised : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Position

    private func positionCard(_ position: Position) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Your position", trailing: Fmt.money(position.marketValue))
            HStack(spacing: 12) {
                positionStat("Shares", Fmt.shares(position.shares))
                positionStat("Avg cost", Fmt.money(position.averageCost))
                positionStat("Unrealized", Fmt.signedMoney(position.unrealizedPnL), tint: Theme.changeColor(position.unrealizedPnL))
            }
            Text("\(Fmt.signedPercent(position.unrealizedPercent)) return on \(Fmt.money(position.costBasis)) invested")
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(Theme.changeColor(position.unrealizedPnL))
        }
        .card()
    }

    private func positionStat(_ title: String, _ value: String, tint: Color = Theme.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Stats

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Key stats")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                StatTile(
                    title: "Previous close",
                    value: quote.map { Fmt.money($0.previousClose) } ?? "—"
                )
                StatTile(title: "Day range", value: dayRangeText)
                StatTile(title: "52-week range", value: yearRangeText)
                StatTile(
                    title: "Volume",
                    value: quote?.volume.map { Fmt.volume($0) } ?? "—"
                )
            }
        }
        .card()
    }

    private var dayRangeText: String {
        guard let quote, let low = quote.dayLow, let high = quote.dayHigh else { return "—" }
        return "\(Fmt.money(low)) – \(Fmt.money(high))"
    }

    private var yearRangeText: String {
        guard let quote, let low = quote.weekLow52, let high = quote.weekHigh52 else { return "—" }
        return "\(Fmt.money(low)) – \(Fmt.money(high))"
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "About")
            HStack(spacing: 6) {
                Text(market.sector(for: symbol))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.surfaceRaised))
                Spacer()
            }
            Text("Prices come from a live public market feed. Your cash, positions and orders in Day Trader are simulated and stay on this device — no brokerage account is connected.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    // MARK: Trade bar

    private var tradeBar: some View {
        HStack(spacing: 10) {
            Button {
                tradeSide = .buy
                showTradeSheet = true
            } label: {
                Text("Buy")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x06170E))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Theme.up)
                    )
            }
            .buttonStyle(.plain)

            Button {
                tradeSide = .sell
                showTradeSheet = true
            } label: {
                Text("Sell")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.down)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Theme.surfaceRaised)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(Theme.down.opacity(0.35), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(.ultraThinMaterial)
    }

    // MARK: Data

    private func loadChart() async {
        isLoading = true
        errorText = nil
        do {
            let data = try await MarketDataService.shared.chart(
                symbol: symbol,
                range: range.apiRange,
                interval: range.apiInterval
            )
            points = data.points
        } catch {
            errorText = error.localizedDescription
        }
        isLoading = false
    }
}
