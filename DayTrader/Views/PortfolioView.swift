import SwiftUI
import Charts

struct PortfolioView: View {
    @EnvironmentObject private var portfolio: PortfolioStore
    @EnvironmentObject private var market: MarketStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    headerCard
                    statsGrid
                    equityCard
                    holdingsCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Day Trader")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: String.self) { symbol in
                SymbolDetailView(symbol: symbol)
            }
            .refreshable {
                await MarketSync.refresh(portfolio: portfolio, market: market)
            }
            .overlay(alignment: .top) {
                if let message = portfolio.alertMessage {
                    ToastView(message: message) {
                        portfolio.alertMessage = nil
                    }
                }
            }
        }
    }

    // MARK: Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Portfolio value").sectionLabel()
                Spacer()
                if market.lastError != nil {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Theme.down)
                            .frame(width: 5, height: 5)
                        Text("Prices offline")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                    }
                } else if let updated = market.lastUpdated {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(market.isRefreshing ? Theme.accent : Theme.up)
                            .frame(width: 5, height: 5)
                        Text("Live · \(Fmt.time(updated))")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            }

            Text(Fmt.money(portfolio.equity))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
                .minimumScaleFactor(0.55)
                .lineLimit(1)

            HStack(spacing: 8) {
                ChangePill(text: Fmt.signedMoney(portfolio.dayChange), value: portfolio.dayChange)
                Text("\(Fmt.signedPercent(portfolio.dayChangePercent)) today")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.changeColor(portfolio.dayChange))
                Spacer()
            }

            Divider().overlay(Theme.stroke)

            HStack(alignment: .top, spacing: 16) {
                miniStat("Cash", Fmt.money(portfolio.cash))
                miniStat("Invested", Fmt.money(portfolio.investedValue))
                miniStat(
                    "Total return",
                    Fmt.signedMoney(portfolio.totalReturn),
                    tint: Theme.changeColor(portfolio.totalReturn)
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x1C2A44), Color(hex: 0x101722)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }

    private func miniStat(_ title: String, _ value: String, tint: Color = Theme.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Stats

    private var statsGrid: some View {
        HStack(spacing: 10) {
            StatTile(
                title: "Day P&L",
                value: Fmt.signedMoney(portfolio.dayChange),
                detail: Fmt.signedPercent(portfolio.dayChangePercent),
                tint: Theme.changeColor(portfolio.dayChange)
            )
            StatTile(
                title: "Total return",
                value: Fmt.signedPercent(portfolio.totalReturnPercent),
                detail: Fmt.signedMoney(portfolio.totalReturn),
                tint: Theme.changeColor(portfolio.totalReturn)
            )
            StatTile(
                title: "Realized P&L",
                value: Fmt.signedMoney(portfolio.realizedPnL),
                detail: "\(portfolio.closedTradeCount) closed",
                tint: Theme.changeColor(portfolio.realizedPnL)
            )
        }
    }

    // MARK: Equity curve

    private var equityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Equity curve",
                trailing: portfolio.snapshots.count > 1 ? Fmt.signedPercent(portfolio.totalReturnPercent) : nil
            )
            if portfolio.snapshots.count > 1 {
                EquityCurveView(
                    snapshots: portfolio.snapshots,
                    tint: Theme.changeColor(portfolio.totalReturn)
                )
                .frame(height: 108)
            } else {
                Text("Your equity curve builds as prices refresh and you place trades.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            }
        }
        .card()
    }

    // MARK: Holdings

    private var holdingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Holdings",
                trailing: portfolio.positions.isEmpty ? nil : "\(portfolio.positions.count)"
            )

            if portfolio.positions.isEmpty {
                EmptyStateView(
                    icon: "tray",
                    title: "No positions yet",
                    message: "Open Markets, pick a stock and place your first simulated trade."
                )
            } else {
                ForEach(portfolio.positions) { position in
                    NavigationLink(value: position.symbol) {
                        holdingRow(position)
                    }
                    .buttonStyle(.plain)

                    if position.id != portfolio.positions.last?.id {
                        Divider().overlay(Theme.stroke)
                    }
                }
            }
        }
        .card()
    }

    private func holdingRow(_ position: Position) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(position.symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(Fmt.shares(position.shares)) sh · avg \(Fmt.money(position.averageCost))")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Sparkline(
                points: market.sparkline(for: position.symbol),
                color: Theme.changeColor(market.quote(for: position.symbol)?.change ?? position.unrealizedPnL),
                lineWidth: 1.4
            )
            .frame(width: 40, height: 22)

            VStack(alignment: .trailing, spacing: 4) {
                Text(Fmt.money(position.marketValue))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                Text("\(Fmt.signedMoney(position.unrealizedPnL)) · \(Fmt.signedPercent(position.unrealizedPercent))")
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.changeColor(position.unrealizedPnL))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 116, alignment: .trailing)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
    }
}

// MARK: - Equity curve

struct EquityCurveView: View {
    let snapshots: [EquitySnapshot]
    let tint: Color

    var body: some View {
        let bounds = domain
        Chart {
            ForEach(snapshots.indices, id: \.self) { index in
                AreaMark(
                    x: .value("Time", snapshots[index].date),
                    yStart: .value("Floor", bounds.lowerBound),
                    yEnd: .value("Equity", snapshots[index].equity)
                )
                .foregroundStyle(
                    LinearGradient(
                        stops: [
                            .init(color: tint.opacity(0.22), location: 0),
                            .init(color: tint.opacity(0.0), location: 0.72)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            ForEach(snapshots.indices, id: \.self) { index in
                LineMark(
                    x: .value("Time", snapshots[index].date),
                    y: .value("Equity", snapshots[index].equity)
                )
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: bounds)
        .clipped()
    }

    private var domain: ClosedRange<Double> {
        let values = snapshots.map { $0.equity }
        guard let minValue = values.min(), let maxValue = values.max() else {
            return 0...1
        }
        let center = (maxValue + minValue) / 2
        // A flat account should read as flat, not as a cliff.
        let span = max(maxValue - minValue, max(center * 0.012, 1))
        let padding = span * 0.16
        return (center - span / 2 - padding)...(center + span / 2 + padding)
    }
}
