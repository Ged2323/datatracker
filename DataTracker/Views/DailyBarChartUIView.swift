import SwiftUI
import DGCharts

struct DailyBarChartUIView: UIViewRepresentable {
    let records: [DailyUsageRecord]
    let budgetGB: Double
    let burnRateGB: Double
    let visibleDays: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> BarChartView {
        let chart = BarChartView()
        chart.delegate = context.coordinator

        chart.dragEnabled = true
        chart.scaleXEnabled = true
        chart.scaleYEnabled = false
        chart.pinchZoomEnabled = false
        chart.doubleTapToZoomEnabled = true
        chart.highlightPerTapEnabled = true
        chart.highlightPerDragEnabled = false
        chart.maxVisibleCount = 400
        chart.legend.enabled = false
        chart.chartDescription.enabled = false
        chart.drawBordersEnabled = false
        chart.backgroundColor = .clear
        chart.extraRightOffset = 16
        chart.extraLeftOffset = 4

        // Let gestures coexist with SwiftUI ScrollView
        for gr in chart.gestureRecognizers ?? [] {
            gr.cancelsTouchesInView = false
        }

        let xAxis = chart.xAxis
        xAxis.labelPosition = .bottom
        xAxis.drawGridLinesEnabled = false
        xAxis.granularityEnabled = true
        xAxis.granularity = 1
        xAxis.labelFont = .systemFont(ofSize: 10)
        xAxis.labelTextColor = .secondaryLabel
        xAxis.avoidFirstLastClippingEnabled = true

        let leftAxis = chart.leftAxis
        leftAxis.axisMinimum = 0
        leftAxis.gridColor = UIColor.separator.withAlphaComponent(0.4)
        leftAxis.labelFont = .systemFont(ofSize: 10)
        leftAxis.labelTextColor = .secondaryLabel
        leftAxis.valueFormatter = GBAxisValueFormatter()
        leftAxis.drawLimitLinesBehindDataEnabled = false

        chart.rightAxis.enabled = false

        let marker = DataMarkerView()
        marker.chartView = chart
        chart.marker = marker

        return chart
    }

    func updateUIView(_ chart: BarChartView, context: Context) {
        configure(chart)
    }

    private func configure(_ chart: BarChartView) {
        guard !records.isEmpty else { chart.data = nil; return }

        let entries: [BarChartDataEntry] = records.enumerated().map { idx, rec in
            BarChartDataEntry(x: Double(idx), y: rec.usageGB)
        }
        let colors: [UIColor] = records.map {
            $0.usageGB > budgetGB ? .systemOrange : .systemBlue
        }

        let dataSet = BarChartDataSet(entries: entries, label: "")
        dataSet.colors = colors
        dataSet.drawValuesEnabled = false
        dataSet.highlightColor = UIColor.label.withAlphaComponent(0.3)

        let data = BarChartData(dataSet: dataSet)
        data.barWidth = 0.7
        chart.data = data

        chart.xAxis.valueFormatter = IndexDateFormatter(records: records)
        chart.xAxis.setLabelCount(min(records.count, 6), force: false)

        chart.leftAxis.removeAllLimitLines()
        if budgetGB > 0 {
            let ll = ChartLimitLine(limit: budgetGB, label: String(format: "Budget %.3f GB/day", budgetGB))
            ll.lineColor = .systemOrange
            ll.lineWidth = 1.5
            ll.lineDashLengths = [5, 3]
            ll.labelPosition = .rightTop
            ll.valueFont = .systemFont(ofSize: 9)
            ll.valueTextColor = .systemOrange
            chart.leftAxis.addLimitLine(ll)
        }
        if burnRateGB > 0 && abs(burnRateGB - budgetGB) > 0.0001 {
            let isOver = burnRateGB > budgetGB
            let pl = ChartLimitLine(limit: burnRateGB, label: String(format: "Pace %.3f GB/day", burnRateGB))
            pl.lineColor = isOver ? .systemRed : .systemGreen
            pl.lineWidth = 1.0
            pl.lineDashLengths = [3, 4]
            pl.labelPosition = .leftTop
            pl.valueFont = .systemFont(ofSize: 9)
            pl.valueTextColor = isOver ? .systemRed : .systemGreen
            chart.leftAxis.addLimitLine(pl)
        }

        (chart.marker as? DataMarkerView)?.records = records

        chart.setVisibleXRangeMaximum(Double(visibleDays))
        chart.setVisibleXRangeMinimum(3)
        chart.moveViewToX(Double(records.count - 1))
        chart.notifyDataSetChanged()
    }

    class Coordinator: NSObject, ChartViewDelegate {}
}

// MARK: - Marker

final class DataMarkerView: MarkerView {
    var records: [DailyUsageRecord] = []

    private let dateLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 10)
        l.textColor = .secondaryLabel
        return l
    }()
    private let gbLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 13, weight: .semibold)
        l.textColor = .label
        return l
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.95)
        layer.cornerRadius = 8
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.2
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 2)
        addSubview(dateLabel)
        addSubview(gbLabel)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func refreshContent(entry: ChartDataEntry, highlight: Highlight) {
        let index = Int(entry.x.rounded())
        guard index >= 0, index < records.count else { return }
        let record = records[index]

        dateLabel.text = record.date.formatted(date: .abbreviated, time: .omitted)
        let gb = record.usageGB
        if gb < 0.001     { gbLabel.text = String(format: "%.4f GB", gb) }
        else if gb < 0.01 { gbLabel.text = String(format: "%.3f GB", gb) }
        else if gb < 0.1  { gbLabel.text = String(format: "%.2f GB", gb) }
        else              { gbLabel.text = String(format: "%.2f GB", gb) }

        dateLabel.sizeToFit()
        gbLabel.sizeToFit()

        let hPad: CGFloat = 10
        let vPad: CGFloat = 7
        let gap: CGFloat = 2
        let w = max(dateLabel.frame.width, gbLabel.frame.width) + hPad * 2
        let h = dateLabel.frame.height + gap + gbLabel.frame.height + vPad * 2
        frame.size = CGSize(width: w, height: h)
        offset = CGPoint(x: -w / 2, y: -(h + 8))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let hPad: CGFloat = 10
        let vPad: CGFloat = 7
        let gap: CGFloat = 2
        dateLabel.frame.origin = CGPoint(x: hPad, y: vPad)
        gbLabel.frame.origin = CGPoint(x: hPad, y: vPad + dateLabel.frame.height + gap)
    }
}

// MARK: - Formatters

private class IndexDateFormatter: AxisValueFormatter {
    private let records: [DailyUsageRecord]
    private let fmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d MMM"
        return f
    }()
    init(records: [DailyUsageRecord]) { self.records = records }
    func stringForValue(_ value: Double, axis: AxisBase?) -> String {
        let i = Int(value.rounded())
        guard i >= 0, i < records.count else { return "" }
        return fmt.string(from: records[i].date)
    }
}

private class GBAxisValueFormatter: AxisValueFormatter {
    func stringForValue(_ value: Double, axis: AxisBase?) -> String {
        if value <= 0     { return "0GB" }
        if value < 0.01   { return String(format: "%.3fGB", value) }
        if value < 0.1    { return String(format: "%.2fGB", value) }
        return String(format: "%.1fGB", value)
    }
}
