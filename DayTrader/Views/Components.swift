import SwiftUI
import Charts

// MARK: - Sparkline

struct Sparkline: View {
    let points: [Double]
    var color: Color = Theme.up
    var lineWidth: CGFloat = 1.6
    var filled: Bool = false

    var body: some View {
        GeometryReader { proxy in
            let values = normalized
            ZStack {
                if filled, values.count > 1 {
                    areaPath(values: values, size: proxy.size)
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.30), color.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                linePath(values: values, size: proxy.size)
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .drawingGroup()
    }

    private var normalized: [Double] {
        guard points.count > 1 else { return [] }
        let minValue = points.min() ?? 0
        let maxValue = points.max() ?? 0
        let span = maxValue - minValue
        if span <= 0 { return points.map { _ in 0.5 } }
        return points.map { ($0 - minValue) / span }
    }

    private func linePath(values: [Double], size: CGSize) -> Path {
        var path = Path()
        guard values.count > 1, size.width > 0, size.height > 0 else { return path }
        let inset: CGFloat = lineWidth / 2 + 1
        let usableHeight = max(size.height - inset * 2, 1)
        let stepX = size.width / CGFloat(values.count - 1)
        for (index, value) in values.enumerated() {
            let x = CGFloat(index) * stepX
            let y = inset + usableHeight * (1 - CGFloat(value))
            if index == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        return path
    }

    private func areaPath(values: [Double], size: CGSize) -> Path {
        var path = linePath(values: values, size: size)
        guard values.count > 1 else { return path }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }
}

// MARK: - Pills and tiles

struct ChangePill: View {
    let text: String
    let value: Double
    var compact: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: compact ? 11 : 12, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(Theme.changeColor(value))
            .padding(.horizontal, compact ? 7 : 9)
            .padding(.vertical, compact ? 3 : 4)
            .background(Capsule().fill(Theme.softColor(value)))
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var detail: String? = nil
    var tint: Color = Theme.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let detailText = detail {
                Text(detailText)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).sectionLabel()
            Spacer()
            if let trailingText = trailing {
                Text(trailingText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}

// MARK: - Toast

struct ToastView: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.surfaceRaised)
                .shadow(color: .black.opacity(0.4), radius: 18, y: 6)
        )
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .task {
            try? await Task.sleep(nanoseconds: 7_000_000_000)
            onDismiss()
        }
    }
}

// MARK: - Chart

struct PriceChartView: View {
    let points: [PricePoint]
    let tint: Color
    var height: CGFloat = 200

    var body: some View {
        let bounds = domain
        Chart {
            ForEach(points.indices, id: \.self) { index in
                AreaMark(
                    x: .value("Time", points[index].date),
                    yStart: .value("Floor", bounds.lowerBound),
                    yEnd: .value("Price", points[index].close)
                )
                .foregroundStyle(
                    LinearGradient(
                        stops: [
                            .init(color: tint.opacity(0.30), location: 0),
                            .init(color: tint.opacity(0.0), location: 0.88)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            ForEach(points.indices, id: \.self) { index in
                LineMark(
                    x: .value("Time", points[index].date),
                    y: .value("Price", points[index].close)
                )
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
        .chartYScale(domain: bounds)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: height)
        .clipped()
    }

    private var domain: ClosedRange<Double> {
        let closes = points.map { $0.close }
        guard let minValue = closes.min(), let maxValue = closes.max() else { return 0...1 }
        let center = (maxValue + minValue) / 2
        // Keep at least a 1% window so a small move is not drawn as a cliff.
        let span = max(maxValue - minValue, max(center * 0.01, 0.5))
        let padding = span * 0.14
        return (center - span / 2 - padding)...(center + span / 2 + padding)
    }
}

// MARK: - Rows

struct SymbolRow: View {
    let symbol: String
    let name: String
    let quote: Quote?

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(name)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 6)

            Sparkline(
                points: quote?.intraday.map { $0.close } ?? [],
                color: Theme.changeColor(quote?.change ?? 0),
                lineWidth: 1.4
            )
            .frame(width: 54, height: 26)

            VStack(alignment: .trailing, spacing: 3) {
                Text(quote.map { Fmt.money($0.price) } ?? "—")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                Text(quote.map { Fmt.signedPercent($0.changePercent) } ?? "")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.changeColor(quote?.change ?? 0))
            }
            .frame(width: 82, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .padding(.horizontal, 20)
    }
}
