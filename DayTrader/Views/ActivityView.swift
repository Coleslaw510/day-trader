import SwiftUI

struct ActivityView: View {
    @EnvironmentObject private var portfolio: PortfolioStore
    @EnvironmentObject private var market: MarketStore

    @State private var showResetConfirmation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    summaryCard
                    if !portfolio.orders.isEmpty {
                        ordersCard
                    }
                    historyCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Reset") {
                        showResetConfirmation = true
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                }
            }
            .navigationDestination(for: String.self) { symbol in
                SymbolDetailView(symbol: symbol)
            }
            .refreshable {
                await MarketSync.refresh(portfolio: portfolio, market: market)
            }
            .alert("Reset the account?", isPresented: $showResetConfirmation) {
                Button("Reset", role: .destructive) {
                    portfolio.reset()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears every position, trade and open order and restores \(Fmt.money(portfolio.startingCash)) of simulated cash.")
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

    // MARK: Summary

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Track record")
            HStack(spacing: 10) {
                StatTile(
                    title: "Realized P&L",
                    value: Fmt.signedMoney(portfolio.realizedPnL),
                    tint: Theme.changeColor(portfolio.realizedPnL)
                )
                StatTile(
                    title: "Total return",
                    value: Fmt.signedPercent(portfolio.totalReturnPercent),
                    tint: Theme.changeColor(portfolio.totalReturn)
                )
                StatTile(
                    title: "Win rate",
                    value: winRateText,
                    detail: "\(portfolio.winningTradeCount) of \(portfolio.closedTradeCount)"
                )
            }
            HStack(spacing: 14) {
                Text("\(portfolio.trades.count) \(portfolio.trades.count == 1 ? "trade" : "trades")")
                Text("·")
                Text("\(portfolio.positions.count) \(portfolio.positions.count == 1 ? "position" : "positions")")
                Text("·")
                Text("\(portfolio.orders.count) open order\(portfolio.orders.count == 1 ? "" : "s")")
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.textTertiary)
        }
        .card()
    }

    private var winRateText: String {
        guard portfolio.closedTradeCount > 0 else { return "—" }
        let rate = Double(portfolio.winningTradeCount) / Double(portfolio.closedTradeCount) * 100
        return String(format: "%.0f%%", rate)
    }

    // MARK: Open orders

    private var ordersCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Open limit orders", trailing: "\(portfolio.orders.count)")

            ForEach(portfolio.orders) { order in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(order.side == .buy ? "BUY" : "SELL")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(order.side == .buy ? Theme.up : Theme.down)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Theme.softColor(order.side == .buy ? 1 : -1)))
                            Text(order.symbol)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                        }
                        Text("\(Fmt.shares(order.shares)) sh @ \(Fmt.money(order.limitPrice))")
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(Theme.textSecondary)
                        Text("Placed \(Fmt.relative(order.createdAt))")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.textTertiary)
                    }

                    Spacer(minLength: 6)

                    if let quote = market.quote(for: order.symbol) {
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(Fmt.money(quote.price))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(Theme.textPrimary)
                            Text("last")
                                .font(.system(size: 9))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }

                    Button {
                        portfolio.cancelOrder(order.id)
                    } label: {
                        Text("Cancel")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.surfaceRaised)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)

                if order.id != portfolio.orders.last?.id {
                    Divider().overlay(Theme.stroke)
                }
            }
        }
        .card()
    }

    // MARK: History

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Trade history", trailing: portfolio.trades.isEmpty ? nil : "\(portfolio.trades.count)")

            if portfolio.trades.isEmpty {
                EmptyStateView(
                    icon: "clock.arrow.circlepath",
                    title: "No trades yet",
                    message: "Every simulated fill you make will show up here with its realized profit or loss."
                )
            } else {
                ForEach(Array(portfolio.trades.prefix(80))) { trade in
                    NavigationLink(value: trade.symbol) {
                        tradeRow(trade)
                    }
                    .buttonStyle(.plain)

                    if trade.id != portfolio.trades.prefix(80).last?.id {
                        Divider().overlay(Theme.stroke)
                    }
                }
            }
        }
        .card()
    }

    private func tradeRow(_ trade: Trade) -> some View {
        HStack(spacing: 10) {
            Text(trade.side == .buy ? "BUY" : "SELL")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(trade.side == .buy ? Theme.up : Theme.down)
                .frame(width: 42, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Theme.softColor(trade.side == .buy ? 1 : -1))
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(trade.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(Fmt.shares(trade.shares)) sh @ \(Fmt.money(trade.price)) · \(Fmt.dayAndTime(trade.date))")
                    .font(.system(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 3) {
                Text(Fmt.money(trade.value))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                if let realized = trade.realizedPnL {
                    Text(Fmt.signedMoney(realized))
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.changeColor(realized))
                } else {
                    Text("open")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
    }
}
