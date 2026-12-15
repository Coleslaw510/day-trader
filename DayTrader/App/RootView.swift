import SwiftUI

struct RootView: View {
    @EnvironmentObject private var portfolio: PortfolioStore
    @EnvironmentObject private var market: MarketStore
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            PortfolioView()
                .tabItem { Label("Portfolio", systemImage: "chart.pie.fill") }
                .tag(0)

            MarketsView()
                .tabItem { Label("Markets", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(1)

            ActivityView()
                .tabItem { Label("Activity", systemImage: "list.bullet.rectangle.portrait.fill") }
                .tag(2)

            LearnView()
                .tabItem { Label("Learn", systemImage: "book.fill") }
                .tag(3)
        }
        .tint(Theme.accent)
        .task { await refreshLoop() }
    }

    private func refreshLoop() async {
        await MarketSync.refresh(portfolio: portfolio, market: market)

        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            if Task.isCancelled { return }
            await MarketSync.refresh(portfolio: portfolio, market: market)
        }
    }
}
