import SwiftUI

struct LearnView: View {
    private struct Lesson: Identifiable {
        let id: String
        let title: String
        let body: String
    }

    private struct Topic: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let lessons: [Lesson]
    }

    private let topics: [Topic] = [
        Topic(
            id: "orders",
            title: "Orders",
            subtitle: "How a trade actually gets filled",
            lessons: [
                Lesson(
                    id: "market",
                    title: "Market order",
                    body: "A market order asks to trade right now at whatever the current price is. It fills fast, but you do not control the exact price. In Day Trader a market order fills at the last live price on screen."
                ),
                Lesson(
                    id: "limit",
                    title: "Limit order",
                    body: "A limit order says \"do not pay more than this\" (buy) or \"do not sell for less than this\" (sell). It only fills when the market reaches your price. You get price control, but the trade may never happen. Day Trader keeps limit orders on your device and fills them while the app is open."
                ),
                Lesson(
                    id: "spread",
                    title: "Bid, ask and the spread",
                    body: "The bid is the highest price buyers will pay, the ask is the lowest price sellers will accept, and the gap between them is the spread. Wide spreads mean it costs more to get in and out, which matters most on thin, low-volume stocks."
                )
            ]
        ),
        Topic(
            id: "numbers",
            title: "The numbers",
            subtitle: "Reading your account correctly",
            lessons: [
                Lesson(
                    id: "pnl",
                    title: "Unrealized vs realized P&L",
                    body: "Unrealized profit or loss is what your open positions are worth versus what you paid — it moves every time the price changes. Realized P&L is locked in the moment you sell. Only realized P&L is truly yours."
                ),
                Lesson(
                    id: "average",
                    title: "Average cost",
                    body: "If you buy the same stock more than once, Day Trader blends the fills into one average cost. Your position's return is measured against that blended number, which is why adding to a winner can lower your percentage gain even while your dollar profit grows."
                ),
                Lesson(
                    id: "daychange",
                    title: "Day change vs total return",
                    body: "Day change compares today's equity to yesterday's closing prices, so it measures one session. Total return compares equity to the cash you started with, so it measures the whole experiment. Both are useful, and they rarely agree."
                )
            ]
        ),
        Topic(
            id: "risk",
            title: "Risk",
            subtitle: "The part that decides whether you survive",
            lessons: [
                Lesson(
                    id: "sizing",
                    title: "Position sizing",
                    body: "How much you put into one idea matters more than how right you are. Risking a small slice of your account on each trade keeps a bad streak from ending the game. Try risking one to two percent of equity per idea."
                ),
                Lesson(
                    id: "diversify",
                    title: "Concentration",
                    body: "Ten positions that all move with the same theme — say, five semiconductor names — behave like one big position. Diversification is about owning things that react differently, not about owning a lot of tickers."
                ),
                Lesson(
                    id: "stops",
                    title: "Exits before entries",
                    body: "Decide where you are wrong before you buy. A stop loss is a pre-planned exit at a level that proves your thesis broken. Without one, small losses turn into large ones because deciding to sell is hardest exactly when you need to."
                ),
                Lesson(
                    id: "volatility",
                    title: "Volatility and drawdowns",
                    body: "High-volatility names can move several percent in a day. That means both faster gains and faster losses. A drawdown is the drop from your peak equity; watching yours in the equity curve teaches you how much pain you can actually tolerate."
                )
            ]
        ),
        Topic(
            id: "practice",
            title: "Practice",
            subtitle: "Getting something out of the simulation",
            lessons: [
                Lesson(
                    id: "journal",
                    title: "Write the thesis",
                    body: "Before a trade, note in one sentence why you are buying and what would prove you wrong. If you cannot write it, you do not have a trade — you have a feeling."
                ),
                Lesson(
                    id: "process",
                    title: "Judge the process, not the outcome",
                    body: "A good decision can lose money and a careless one can make money. Review your trades for whether the reasoning held up, not only for whether the P&L was green."
                ),
                Lesson(
                    id: "reset",
                    title: "Start clean when you break the rules",
                    body: "If you catch yourself revenge trading or oversizing, reset the account from the Activity tab. Starting from a clean balance is cheaper here than it is in a real brokerage account."
                )
            ]
        )
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    introCard

                    ForEach(topics) { topic in
                        topicCard(topic)
                    }

                    disclaimerCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Learn")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Trading, without the tuition")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text("Day Trader gives you a simulated brokerage account and real market prices. You start with $100,000 of fake cash, place real-feeling orders against live quotes, and see exactly what your decisions would have earned or cost.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func topicCard(_ topic: Topic) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(topic.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(topic.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }

            ForEach(topic.lessons) { lesson in
                DisclosureGroup {
                    Text(lesson.body)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                } label: {
                    Text(lesson.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                }
                .tint(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var disclaimerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Read this").sectionLabel()
            Text("Day Trader is a personal simulation. Quotes come from a public market data feed and can be delayed or wrong, fills are idealized, and nothing here is financial advice. No orders are sent to any exchange and no real money is ever at risk.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
