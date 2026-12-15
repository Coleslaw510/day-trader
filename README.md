# Day Trader

A personal iOS app for **simulated** stock trading against **live** market prices. You start with $100,000 of fake cash, real quotes from a public market feed, and a ledger that tells you exactly what your decisions would have earned or cost. No brokerage account, no real money, no risk.

SwiftUI, iOS 17+, no third-party dependencies.

## What it looks like

<p align="center">
  <img src="docs/screenshots/portfolio-position.png" width="250" alt="Portfolio with a position" />
  <img src="docs/screenshots/markets.png" width="250" alt="Watchlist with live quotes" />
  <img src="docs/screenshots/symbol-detail.png" width="250" alt="Symbol detail with intraday chart" />
</p>
<p align="center">
  <img src="docs/screenshots/trade-ticket.png" width="250" alt="Buy ticket with live price" />
  <img src="docs/screenshots/activity.png" width="250" alt="Track record and trade history" />
  <img src="docs/screenshots/learn.png" width="250" alt="Learn tab" />
</p>

These screenshots are captured automatically by the UI test suite on an iPhone 16 Pro simulator.

## What it does

- **Live prices.** Quotes, intraday sparklines and charts come from the public Yahoo Finance chart/search endpoints. Only ticker symbols leave the device, and no API key is needed.
- **Market orders.** Buy and sell at the last live price, in whole or fractional shares, with a cash check before every fill.
- **Limit orders.** Place a resting order at your price. It fills automatically while the app is open once the market crosses your limit.
- **A real ledger.** Average-cost blending, realized vs unrealized P&L, day change versus total return, and an equity curve that records your account over time.
- **Watchlist and search.** Ten starters, swipe to add or remove, and search by ticker or company name.
- **Learn tab.** Plain-language notes on market vs limit orders, spread, position sizing, drawdowns, and process over outcome.

Everything persists locally as JSON in the app's Documents directory. Reset the account any time from the Activity tab.

## How it is put together

| Layer | Files | Responsibility |
|---|---|---|
| Market data | `MarketDataService.swift` | Yahoo chart/search requests, decoding, per-symbol error handling |
| Ledger | `PortfolioStore.swift` | Cash, positions, average cost, realized P&L, limit-order fills, persistence |
| Live state | `MarketStore.swift`, `MarketSync.swift` | Quote cache, watchlist, search debounce, the 20-second refresh pass |
| UI | `Views/*` | Portfolio, Markets, Symbol detail, Trade ticket, Activity, Learn |

A few deliberate choices:

- **Prices are pulled per symbol** rather than through a batch quote endpoint, because Yahoo's batch endpoint now requires a crumb and cookie. Per-symbol chart requests work unauthenticated, and they return the intraday series the sparklines need.
- **Limit orders fill only while the app is open.** There is no background execution; a fill happens on the next refresh after the price crosses your limit.
- **Day P&L measures a position opened today from its cost basis**, not from yesterday's close, so a fresh purchase does not appear to have lost money overnight.
- **All state is local.** There is no account, no server, and no sync. Deleting the app deletes the account.

## Build the unsigned IPA

Every push to `main` (or a manual **Run workflow**) triggers `Build unsigned IPA` on a GitHub-hosted macOS runner. It installs XcodeGen, generates the project, builds the Release app for `iphoneos` with `CODE_SIGNING_ALLOWED=NO`, wraps the `.app` in `Payload/` and zips it into `DayTrader-unsigned.ipa`, then uploads it as the `DayTrader-unsigned-ipa` artifact.

```sh
gh run download --repo Coleslaw510/day-trader --name DayTrader-unsigned-ipa
```

## Tests and screenshots

The `Verify (tests and screenshots)` workflow runs on a simulator:

- **Unit tests** (`DayTraderTests`) cover the ledger math (average cost, partial and full sells, realized P&L, insufficient funds and shares, limit-order fills, reset), chart decoding against a captured fixture, an error payload, and a live quote when the network allows.
- **UI test** (`DayTraderUITests`) launches the real app, waits for live quotes, walks Portfolio → Markets → Symbol → trade ticket, submits a buy, and attaches a screenshot of every screen. Those attachments are exported and uploaded as the `ui-screenshots` artifact — the images in this README come from that run.

Run them locally with:

```sh
xcodegen generate
xcodebuild test -scheme DayTraderTests -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
xcodebuild test -scheme DayTraderUITests -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

## Build locally

Requires macOS with Xcode 16+.

```sh
brew install xcodegen
xcodegen generate
open DayTrader.xcodeproj
```

Set your own signing team in the target's Signing & Capabilities tab to run on a device.

## Signing the unsigned IPA yourself

The IPA from CI has no signature, so iOS refuses it until you sign it with your own certificate. Typical routes:

- **Sideloadly / AltStore / SideStore** — sign with a free or paid Apple ID and install over USB or Wi-Fi.
- **Apple Configurator** — for a supervised device with a distribution certificate.
- **`codesign` + `ios-deploy`** — re-sign `Payload/DayTrader.app` with your provisioning profile, then re-zip as an `.ipa`.

A free Apple ID certificate expires after 7 days and allows 3 apps at a time; a paid developer account gives a year.

## Notes and limits

- Quotes come from a public feed, not an exchange-grade tick stream. They can be delayed, and outside market hours the "last" price is the previous close.
- Fills are idealized: no slippage, no commission, no partial fills.
- Market cap, financials and news are intentionally out of scope.
- Nothing here is financial advice. It is a sandbox for learning how orders, P&L and risk behave.

## License

Personal project, no license granted for redistribution.
