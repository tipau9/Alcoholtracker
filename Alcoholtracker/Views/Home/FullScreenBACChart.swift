import SwiftUI
import Charts

// MARK: - FullScreenBACChart (Feature 8)
// Full-screen interactive BAC chart, opened by tapping the chart on HomeView.
// Shows the night itself: from the first drink to half an hour past sober, so
// the curve fills the screen instead of hugging the left edge of a 24 h axis.

struct FullScreenBACChart: View {

    let session: SessionViewModel
    let profile: UserProfile?

    @Environment(\.dismiss) private var dismiss
    @State private var points: [BACCalculator.BACPoint] = []
    @State private var selectedPoint: BACCalculator.BACPoint?

    // Legal limit for this user: 0,0 ‰ in der Probezeit, sonst 0,5 ‰.
    private var drivingLimit: Double { profile?.drivingLimit ?? 0.5 }

    private var peak: BACCalculator.BACPoint? { points.max { $0.bac < $1.bac } }

    private var yMax: Double {
        max((peak?.bac ?? 0) * 1.2, drivingLimit + 0.2, 0.3)
    }

    // Axis labels every 1, 2, 3 or 6 hours, so they never crowd each other.
    private var hourStride: Int {
        guard let first = points.first?.date, let last = points.last?.date else { return 1 }
        let hours = last.timeIntervalSince(first) / 3600
        return hours <= 5 ? 1 : hours <= 10 ? 2 : hours <= 18 ? 3 : 6
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                readout
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                chart
                    .padding(.leading, 12)
                    .padding(.trailing, 8)
                    .padding(.top, 16)
                    .frame(maxHeight: .infinity)
                legend
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
            }
        }
        // Computed once and refreshed every minute, not per drag event.
        .task {
            while !Task.isCancelled {
                points = session.nightCurve()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Promille-Verlauf")
                    .font(.system(size: 26, weight: .light, design: .serif))
                    .foregroundStyle(Color.appText)
                Text("Vom ersten Drink bis nüchtern")
                    .font(.appCaption)
                    .foregroundStyle(Color.appTextDim)
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.appTextDim)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Schließen")
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 4)
    }

    // Always there (current value, or the touched point while scrubbing), so
    // touching the chart never pushes it down.
    private var readout: some View {
        let value = selectedPoint?.bac ?? session.currentBAC
        let caption = selectedPoint.map { $0.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)) + " Uhr" } ?? "Jetzt"
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(String(format: "%.2f", locale: germanLocale, value))
                .font(.system(size: 42, weight: .light, design: .serif))
                .foregroundStyle(Color.appAccent)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text("‰")
                .scaledFont(size: 18, weight: .medium)
                .foregroundStyle(Color.appAccent.opacity(0.7))
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(caption)
                    .scaledFont(size: 15, weight: .semibold, design: .monospaced)
                    .foregroundStyle(Color.appTextDim)
                if selectedPoint == nil, let peak {
                    Text("Peak \(String(format: "%.2f", locale: germanLocale, peak.bac)) ‰ um \(peak.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                }
            }
        }
        .frame(height: 56)
    }

    // Extracted so the ForEach resolves unambiguously as ChartContent (inline in
    // a Chart {} the type-checker can otherwise pick MapContentBuilder and fail).
    @ChartContentBuilder
    private func curveMarks(_ points: [BACCalculator.BACPoint]) -> some ChartContent {
        ForEach(points) { pt in
            pointMarks(pt)
        }
    }

    // Per-point marks isolated in their own @ChartContentBuilder function so the
    // ForEach closure is a single, explicitly-ChartContent expression (a bare
    // multi-mark ForEach body lets the type-checker pick MapContentBuilder).
    @ChartContentBuilder
    private func pointMarks(_ pt: BACCalculator.BACPoint) -> some ChartContent {
        AreaMark(
            x: .value("Zeit", pt.date),
            y: .value("BAC", pt.bac)
        )
        .foregroundStyle(
            LinearGradient(
                colors: [Color.appAccent.opacity(0.35), Color.appAccent.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .interpolationMethod(.monotone)

        LineMark(
            x: .value("Zeit", pt.date),
            y: .value("BAC", pt.bac)
        )
        .foregroundStyle(Color.appAccent)
        .lineStyle(StrokeStyle(lineWidth: 2.5))
        .interpolationMethod(.monotone)
    }

    private var chart: some View {
        Chart {
            curveMarks(points)

            // In der Probezeit liegt die Grenze bei 0,0 ‰ (auf der Achse), eine
            // Linie dort wäre nutzlos, deshalb nur bei einer echten Grenze zeigen.
            // Its value is in the legend; a label on the line ran into the curve.
            if drivingLimit > 0 {
                RuleMark(y: .value("Fahrgrenze", drivingLimit))
                    .foregroundStyle(Color.statusRed.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
            }

            RuleMark(x: .value("Jetzt", Date()))
                .foregroundStyle(Color.appTextDim.opacity(0.4))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))

            if let pt = selectedPoint {
                PointMark(
                    x: .value("Zeit", pt.date),
                    y: .value("BAC", pt.bac)
                )
                .foregroundStyle(Color.appAccent)
                .symbolSize(80)
            } else if let peak, peak.bac > 0.01 {
                PointMark(
                    x: .value("Zeit", peak.date),
                    y: .value("BAC", peak.bac)
                )
                .foregroundStyle(Color.appAccent)
                .symbolSize(40)
            }
        }
        .chartYScale(domain: 0...yMax)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: hourStride)) { value in
                AxisGridLine().foregroundStyle(Color.appBorder.opacity(0.5))
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text(d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                            .scaledFont(size: 10)
                            .foregroundStyle(Color.appTextDim)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { value in
                AxisGridLine().foregroundStyle(Color.appBorder.opacity(0.3))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(String(format: "%.1f", locale: germanLocale, v))
                            .scaledFont(size: 10)
                            .foregroundStyle(Color.appTextDim)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { drag in
                                guard let plot = proxy.plotFrame else { return }
                                let x = drag.location.x - geo[plot].minX
                                if let date: Date = proxy.value(atX: x) {
                                    selectedPoint = points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
                                }
                            }
                            .onEnded { _ in selectedPoint = nil }
                    )
                    // One tick per 15 min of curve while scrubbing, whatever the point density.
                    .sensoryFeedback(.selection, trigger: selectedPoint.map { Int($0.date.timeIntervalSince1970 / 900) }) { _, new in new != nil }
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 20) {
            HStack(spacing: 5) {
                Circle().fill(Color.appAccent).frame(width: 7, height: 7)
                Text("Verlauf").font(.appMicro).foregroundStyle(Color.appTextDim)
            }
            if drivingLimit > 0 {
                HStack(spacing: 5) {
                    Rectangle().fill(Color.statusRed.opacity(0.7)).frame(width: 14, height: 1.5)
                    Text("Grenze \(String(format: "%.1f", locale: germanLocale, drivingLimit)) ‰")
                        .font(.appMicro).foregroundStyle(Color.appTextDim)
                }
            }
            HStack(spacing: 5) {
                Rectangle().fill(Color.appTextDim.opacity(0.5)).frame(width: 14, height: 1)
                Text("Jetzt").font(.appMicro).foregroundStyle(Color.appTextDim)
            }
            Spacer()
        }
    }
}
