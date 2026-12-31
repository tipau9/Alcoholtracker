import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - BAC Trend

enum BACTrend: Equatable {
    case rising, stable, falling

    var symbol: String {
        switch self {
        case .rising:  return "arrow.up.forward"
        case .stable:  return "minus"
        case .falling: return "arrow.down.forward"
        }
    }

    // VoiceOver word for the arrow next to the number.
    var spokenName: String {
        switch self {
        case .rising:  return "steigend"
        case .stable:  return "gleichbleibend"
        case .falling: return "sinkend"
        }
    }

    var tintColor: Color {
        switch self {
        case .rising:  return Color.statusOrange
        case .stable:  return Color.appTextDim
        case .falling: return Color.statusGreen
        }
    }
}

// MARK: - BAC Display Section

struct BACDisplaySection: View {
    let bac: Double
    let status: BACStatus
    let trend: BACTrend
    let skin: StatusSkin

    private var reducedMotion: Bool { AppTheme.shared.reducedMotion }

    // Subtle breathing of the glow behind the number while any alcohol is in
    // the system; static when sober.
    @State private var glowPulse = false

    private var shouldPulse: Bool { !reducedMotion && bac > 0.01 }

    private var spokenValue: String {
        bac > 0.01 ? "\(bac.bacFormatted) Promille, \(trend.spokenName)" : "\(bac.bacFormatted) Promille"
    }

    private var glowScale: CGFloat {
        if reducedMotion { return 1.0 }
        return glowPulse ? 1.07 : 0.96
    }

    private var glowOpacity: Double {
        if reducedMotion { return 0.82 }
        return glowPulse ? 1.0 : 0.72
    }

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [status.color.opacity(0.10), Color.clear],
                            center: .center,
                            startRadius: 60,
                            endRadius: 140
                        )
                    )
                    .frame(width: 280, height: 280)
                    .animation(reducedMotion ? nil : .easeInOut(duration: 0.6), value: status)
                    .scaleEffect(glowScale)
                    .opacity(glowOpacity)
                    .animation(
                        shouldPulse
                            ? .easeInOut(duration: 2.4).repeatForever(autoreverses: true)
                            : nil,
                        value: glowPulse
                    )
                    .onAppear { glowPulse = shouldPulse }
                    .onChange(of: shouldPulse) { _, pulse in glowPulse = pulse }

                Circle()
                    .strokeBorder(status.color.opacity(0.20), lineWidth: 1)
                    .frame(width: 220, height: 220)
                    .animation(reducedMotion ? nil : .easeInOut(duration: 0.6), value: status)

                VStack(spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text(bac.bacFormatted)
                            .font(.appDisplay)
                            .foregroundStyle(Color.appText)
                            .monospacedDigit()

                        if bac > 0.01 {
                            Image(systemName: trend.symbol)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(trend.tintColor)
                                .animation(reducedMotion ? nil : .easeInOut(duration: 0.3), value: trend)
                        }
                    }

                    Text("‰")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                        .offset(y: -4)
                }
                // One phrase instead of number, "‰" and arrow read separately.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenValue)
            }

            StatusPill(status: status, skin: skin)
        }
    }
}

// MARK: - BAC Curve Chart

struct BACCurveChartView: View {
    let session: SessionViewModel
    let warningThreshold: Double

    @State private var showFullDay = false

    // 0 -> 1 once on first appearance: the curve draws itself from left to right.
    @State private var chartReveal: CGFloat = 0

    private var displayPoints: [BACCalculator.BACPoint] {
        showFullDay ? session.bacCurve24h : session.bacCurve
    }

    // Extracted so the ForEach resolves unambiguously as ChartContent. Inline in
    // a Chart {} the type-checker can otherwise (non-deterministically) try to
    // treat ForEach as MapContent and fail with a MapContentBuilder error.
    @ChartContentBuilder
    private func curveMarks(_ points: [BACCalculator.BACPoint]) -> some ChartContent {
        ForEach(points) { p in
            pointMarks(p)
        }
    }

    // The per-point marks live in their own @ChartContentBuilder function so the
    // ForEach closure is a single, explicitly-ChartContent expression. A bare
    // multi-mark ForEach body lets the type-checker pick MapContentBuilder.
    @ChartContentBuilder
    private func pointMarks(_ p: BACCalculator.BACPoint) -> some ChartContent {
        AreaMark(
            x: .value("Zeit", p.date),
            y: .value("BAC", p.bac)
        )
        .foregroundStyle(
            LinearGradient(
                colors: [Color.appAccent.opacity(0.22), Color.clear],
                startPoint: UnitPoint.top,
                endPoint: UnitPoint.bottom
            )
        )
        .interpolationMethod(.catmullRom)

        LineMark(
            x: .value("Zeit", p.date),
            y: .value("BAC", p.bac)
        )
        .foregroundStyle(Color.appAccent)
        .lineStyle(StrokeStyle(lineWidth: 1.5))
        .interpolationMethod(.catmullRom)
    }

    // One dot on the curve per logged drink inside the visible window. The y
    // value is taken from the nearest curve sample so the dot sits on the line.
    private struct DrinkDot: Identifiable {
        let id: UUID
        let date: Date
        let bac: Double
    }

    private func drinkDotItems(_ points: [BACCalculator.BACPoint]) -> [DrinkDot] {
        guard let first = points.first?.date, let last = points.last?.date else { return [] }
        return session.drinks.compactMap { drink in
            guard drink.timestamp >= first, drink.timestamp <= last else { return nil }
            let nearest = points.min {
                abs($0.date.timeIntervalSince(drink.timestamp)) < abs($1.date.timeIntervalSince(drink.timestamp))
            }
            guard let nearest else { return nil }
            return DrinkDot(id: drink.id, date: drink.timestamp, bac: nearest.bac)
        }
    }

    // Separate @ChartContentBuilder for the same reason as curveMarks: a bare
    // ForEach inline in Chart {} can flakily resolve as MapContentBuilder.
    @ChartContentBuilder
    private func drinkMarks(_ items: [DrinkDot]) -> some ChartContent {
        ForEach(items) { item in
            PointMark(
                x: .value("Zeit", item.date),
                y: .value("BAC", item.bac)
            )
            .symbolSize(26)
            .foregroundStyle(Color.appAccent)
        }
    }

    var body: some View {
        // Integrate the curve once per render: yMax and the chart marks both need
        // it, and session.bacCurve(24h) is an uncached full integration per access.
        let points = displayPoints
        let yMax = max(1.0, (points.map(\.bac).max() ?? 0) + 0.2)
        let dotItems = drinkDotItems(points)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                SectionLabel(text: "VERLAUF")
                Spacer()
                HStack(spacing: 0) {
                    ChartTimeButton(label: "8h", isSelected: !showFullDay) { showFullDay = false }
                    ChartTimeButton(label: "24h", isSelected: showFullDay)  { showFullDay = true  }
                }
                .background(Color.appBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.appBorder, lineWidth: 0.5)
                )
            }

            Chart {
                curveMarks(points)
                drinkMarks(dotItems)

                RuleMark(y: .value("Grenzwert", warningThreshold))
                    .foregroundStyle(Color.statusOrange.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text(warningThreshold.permilleString)
                            .font(.appMicro)
                            .foregroundStyle(Color.statusOrange)
                    }

                RuleMark(x: .value("Jetzt", Date()))
                    .foregroundStyle(Color.appBorder.opacity(0.8))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: showFullDay ? 4 : 2)) { _ in
                    AxisValueLabel(format: .dateTime.hour(.twoDigits(amPM: .omitted)))
                        .foregroundStyle(Color.appTextDim)
                    AxisGridLine()
                        .foregroundStyle(Color.appBorder.opacity(0.4))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .stride(by: 0.5)) { val in
                    if let v = val.as(Double.self), v >= 0 {
                        AxisValueLabel {
                            Text(String(format: "%.1f", locale: germanLocale, v))
                                .font(.appMicro)
                                .foregroundStyle(Color.appTextDim)
                        }
                        AxisGridLine()
                            .foregroundStyle(Color.appBorder.opacity(0.4))
                    }
                }
            }
            .chartYScale(domain: 0...yMax)
            .frame(height: 140)
            .animation(.appGentle, value: showFullDay)
            .mask(alignment: .leading) {
                Rectangle().scaleEffect(x: chartReveal, y: 1, anchor: .leading)
            }
            .onAppear {
                guard chartReveal < 1 else { return }
                withAnimation(AppTheme.shared.reducedMotion ? nil : .easeOut(duration: 0.8)) { chartReveal = 1 }
            }
        }
        .padding(16)
        .homeCard(16)
    }
}

struct ChartTimeButton: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.appMicro)
                .foregroundStyle(isSelected ? Color.appBackground : Color.appTextDim)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? Color.appAccent : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.pressable)
        .animation(.appSnappy, value: isSelected)
    }
}
