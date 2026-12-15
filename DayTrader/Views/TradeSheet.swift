import SwiftUI
import UIKit

struct TradeSheet: View {
    let symbol: String
    let initialSide: Trade.Side
    let onComplete: (String) -> Void

    @EnvironmentObject private var market: MarketStore
    @EnvironmentObject private var portfolio: PortfolioStore
    @Environment(\.dismiss) private var dismiss

    @State private var side: Trade.Side
    @State private var inputMode: InputMode = .shares
    @State private var orderType: OrderType = .market
    @State private var amountText = ""
    @State private var limitText = ""
    @State private var errorText: String?

    enum InputMode: String, CaseIterable, Identifiable {
        case shares = "Shares"
        case dollars = "Dollars"
        var id: String { rawValue }
    }

    enum OrderType: String, CaseIterable, Identifiable {
        case market = "Market"
        case limit = "Limit"
        var id: String { rawValue }
    }

    private struct QuickFraction: Identifiable {
        let id: String
        let label: String
        let value: Double
    }

    init(symbol: String, initialSide: Trade.Side, onComplete: @escaping (String) -> Void) {
        self.symbol = symbol
        self.initialSide = initialSide
        self.onComplete = onComplete
        _side = State(initialValue: initialSide)
    }

    // MARK: Derived

    private var price: Double {
        market.quote(for: symbol)?.price ?? 0
    }

    private var enteredAmount: Double {
        let cleaned = amountText.replacingOccurrences(of: ",", with: ".")
        return Double(cleaned) ?? 0
    }

    private var limitPrice: Double? {
        let cleaned = limitText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value > 0 else { return nil }
        return value
    }

    private var quantity: Double {
        guard price > 0 else { return 0 }
        if inputMode == .shares {
            return max(0, enteredAmount)
        }
        return max(0, enteredAmount / price)
    }

    private var executionPrice: Double {
        orderType == .limit ? (limitPrice ?? price) : price
    }

    private var estimatedValue: Double {
        quantity * executionPrice
    }

    private var maxQuantity: Double {
        if side == .buy {
            return price > 0 ? portfolio.cash / price : 0
        }
        return portfolio.sharesOwned(symbol)
    }

    private var quickFractions: [QuickFraction] {
        [
            QuickFraction(id: "25", label: "25%", value: 0.25),
            QuickFraction(id: "50", label: "50%", value: 0.5),
            QuickFraction(id: "max", label: side == .buy ? "Max" : "All", value: 1)
        ]
    }

    private var canSubmit: Bool {
        quantity > 0 && price > 0 && (orderType == .market || limitPrice != nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    sidePicker
                    priceLine
                    amountSection
                    orderTypeSection
                    summarySection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .navigationTitle("\(side == .buy ? "Buy" : "Sell") \(symbol)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Pieces

    private var sidePicker: some View {
        HStack(spacing: 4) {
            ForEach([Trade.Side.buy, Trade.Side.sell], id: \.self) { item in
                Button {
                    side = item
                } label: {
                    Text(item == .buy ? "Buy" : "Sell")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(side == item ? Theme.textPrimary : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(side == item ? Theme.softColor(item == .buy ? 1 : -1) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }

    private var priceLine: some View {
        HStack {
            Text(market.displayName(for: symbol))
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            Spacer()
            Text("Live \(Fmt.money(price))")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
            if let quote = market.quote(for: symbol) {
                Text(Fmt.signedPercent(quote.changePercent))
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.changeColor(quote.change))
            }
        }
        .padding(.horizontal, 4)
    }

    private var amountSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(inputMode == .shares ? "Quantity" : "Amount").sectionLabel()
                Spacer()
                HStack(spacing: 2) {
                    ForEach(InputMode.allCases) { mode in
                        Button {
                            switchMode(mode)
                        } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(inputMode == mode ? Theme.textPrimary : Theme.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(inputMode == mode ? Theme.surfaceRaised : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                Text(inputMode == .shares ? symbol : "USD")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }

            HStack(spacing: 8) {
                ForEach(quickFractions) { item in
                    Button {
                        apply(item.value)
                    } label: {
                        Text(item.label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.surfaceRaised)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .card()
    }

    private var orderTypeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Order type")

            HStack(spacing: 8) {
                orderTypeButton(.market, subtitle: "Fill now at the live price")
                orderTypeButton(.limit, subtitle: "Fill at your price or better")
            }

            if orderType == .limit {
                HStack {
                    Text("Limit price")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    TextField(Fmt.money(price), text: $limitText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 110)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surfaceRaised))

                Text("Limit orders rest on this device and fill automatically while the app is open and the market crosses your price.")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private func orderTypeButton(_ type: OrderType, subtitle: String) -> some View {
        Button {
            orderType = type
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(type.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(orderType == type ? Theme.textPrimary : Theme.textSecondary)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(orderType == type ? Theme.surfaceRaised : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(orderType == type ? Theme.accent.opacity(0.5) : Theme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if let message = errorText {
                errorBanner(message)
            }
            submitButton
            disclaimer
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    private var summarySection: some View {
        VStack(spacing: 9) {
            summaryRow("Estimated shares", Fmt.shares(quantity))
            summaryRow(orderType == .limit ? "Limit price" : "Estimated price", Fmt.money(executionPrice))
            summaryRow(side == .buy ? "Estimated cost" : "Estimated proceeds", Fmt.money(estimatedValue))
            if side == .buy {
                summaryRow("Cash after trade", Fmt.money(portfolio.cash - estimatedValue))
            } else {
                summaryRow("Cash after trade", Fmt.money(portfolio.cash + estimatedValue))
                summaryRow("Shares owned", Fmt.shares(portfolio.sharesOwned(symbol)))
            }
        }
        .card()
    }

    private func summaryRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.down)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.down.opacity(0.12)))
    }

    private var submitButton: some View {
        Button(action: submit) {
            Text(submitTitle)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(side == .buy ? Color(hex: 0x06170E) : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(side == .buy ? Theme.up : Theme.down)
                )
        }
        .buttonStyle(.plain)
        .disabled(!canSubmit)
        .opacity(canSubmit ? 1 : 0.45)
    }

    private var submitTitle: String {
        if quantity <= 0 {
            return orderType == .limit ? "Place limit order" : "Enter an amount"
        }
        let verb = orderType == .limit ? "Place" : (side == .buy ? "Buy" : "Sell")
        return "\(verb) \(Fmt.shares(quantity)) \(symbol) · \(Fmt.money(estimatedValue))"
    }

    private var disclaimer: some View {
        Text("Simulated trade. No real money moves and no order is sent to an exchange.")
            .font(.system(size: 10))
            .foregroundStyle(Theme.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    // MARK: Actions

    private func switchMode(_ mode: InputMode) {
        guard mode != inputMode else { return }
        let currentShares = quantity
        inputMode = mode
        if currentShares <= 0 {
            amountText = ""
            return
        }
        if mode == .dollars {
            amountText = trimmed(currentShares * price)
        } else {
            amountText = trimmed(currentShares)
        }
    }

    private func apply(_ fraction: Double) {
        let target = maxQuantity * fraction
        guard target > 0 else { return }
        if inputMode == .shares {
            amountText = trimmed(target)
        } else {
            amountText = trimmed(target * price)
        }
    }

    private func trimmed(_ value: Double) -> String {
        if value >= 1000 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    private func submit() {
        errorText = nil
        let qty = quantity
        guard qty > 0 else {
            errorText = "Enter an amount to trade."
            return
        }
        guard price > 0 else {
            errorText = "A live price is not available yet. Pull to refresh and try again."
            return
        }

        do {
            if orderType == .limit {
                guard let limit = limitPrice else {
                    errorText = "Enter a limit price above zero."
                    return
                }
                try portfolio.placeLimitOrder(symbol: symbol, side: side, shares: qty, limitPrice: limit)
                finish("Limit order placed: \(side == .buy ? "buy" : "sell") \(Fmt.shares(qty)) \(symbol) at \(Fmt.money(limit)).")
            } else {
                if side == .buy {
                    try portfolio.buy(symbol: symbol, shares: qty, price: price)
                } else {
                    try portfolio.sell(symbol: symbol, shares: qty, price: price)
                }
                finish("\(side == .buy ? "Bought" : "Sold") \(Fmt.shares(qty)) \(symbol) at \(Fmt.money(price)).")
            }
        } catch {
            errorText = error.localizedDescription
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    private func finish(_ message: String) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onComplete(message)
        dismiss()
    }
}
