import SwiftUI

@main
struct DayTraderApp: App {
    @StateObject private var portfolio = PortfolioStore()
    @StateObject private var market = MarketStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(portfolio)
                .environmentObject(market)
                .preferredColorScheme(.dark)
        }
    }
}
