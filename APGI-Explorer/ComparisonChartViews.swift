import Charts
import SwiftUI

extension ComparisonScore {
  static func rows(_ first: QuizProfile, _ second: QuizProfile) -> [ComparisonScore] {
    let fields = [
      (ScoreLabels.reactivity, "epsilon"),
      (ScoreLabels.prioritisation, "precision"),
      (ScoreLabels.threshold, "threshold"),
      (ScoreLabels.bodySignal, "somatic")
    ]
    return fields.map { label, key in
      ComparisonScore(category: label, value1: first.results[key] ?? 0, value2: second.results[key] ?? 0)
    }
  }
}

// MARK: - Radar Comparison Chart

/// Shared canvas coordinates keep grid, axes, data and labels aligned.
nonisolated struct RadarComparisonGeometry {
  let size: CGSize
  let center: CGPoint
  let radius: CGFloat
  let sideLabelWidth: CGFloat

  init(size: CGSize) {
    let size = CGSize(width: size.width.isFinite ? max(0, size.width) : 0,
                      height: size.height.isFinite ? max(0, size.height) : 0)
    self.size = size
    center = CGPoint(x: size.width / 2, y: size.height / 2)
    sideLabelWidth = min(160, size.width * 0.22)
    radius = max(0, min((size.width - sideLabelWidth * 2 - 48) / 2, (size.height - 100) / 2))
  }

  func point(axis: Int, score: Double) -> CGPoint {
    let angle = Double(axis) * .pi / 2 - .pi / 2
    let distance = radius * CGFloat(score.isFinite ? min(max(score, 0), 100) / 100 : 0)
    return CGPoint(x: center.x + distance * cos(angle), y: center.y + distance * sin(angle))
  }

  func labelFrame(axis: Int) -> CGRect {
    let verticalWidth = min(260, max(0, size.width - 32))
    switch axis {
    case 0:
      return CGRect(x: center.x - verticalWidth / 2, y: center.y - radius - 50, width: verticalWidth, height: 44)
    case 1:
      return CGRect(x: center.x + radius + 16, y: center.y - 24, width: sideLabelWidth, height: 48)
    case 2:
      return CGRect(x: center.x - verticalWidth / 2, y: center.y + radius + 6, width: verticalWidth, height: 44)
    default:
      return CGRect(x: center.x - radius - 16 - sideLabelWidth, y: center.y - 24, width: sideLabelWidth, height: 48)
    }
  }
}

struct RadarComparisonChart: View {
  @AppStorage("showChartGrid") private var showChartGrid = true
  let profile1: QuizProfile
  let profile2: QuizProfile

  var body: some View {
    let data = ComparisonScore.rows(profile1, profile2)
    VStack(spacing: 16) {
      GeometryReader { proxy in
        let geometry = RadarComparisonGeometry(size: proxy.size)
        ZStack {
          if showChartGrid {
            ForEach(1...5, id: \.self) { level in
              Circle()
                .stroke(Color.gray.opacity(0.15), lineWidth: 1)
                .frame(width: geometry.radius * CGFloat(level) * 0.4,
                       height: geometry.radius * CGFloat(level) * 0.4)
                .position(geometry.center)
            }

          }
          ForEach(0..<4, id: \.self) { axis in
            Path { path in
              path.move(to: geometry.center)
              path.addLine(to: geometry.point(axis: axis, score: 100))
            }
            .stroke(Color.gray.opacity(0.25), lineWidth: 1)
          }

          profilePolygon(values: data.map { Double($0.value1) }, geometry: geometry, color: .blue)
          profilePolygon(values: data.map { Double($0.value2) }, geometry: geometry, color: .orange)

          ForEach(Array(data.enumerated()), id: \.offset) { axis, item in
            Circle().fill(Color.blue).frame(width: 8, height: 8)
              .position(geometry.point(axis: axis, score: Double(item.value1)))
            Circle().fill(Color.orange).frame(width: 8, height: 8)
              .position(geometry.point(axis: axis, score: Double(item.value2)))

            let labelFrame = geometry.labelFrame(axis: axis)
            Text(item.category)
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(.primary)
              .multilineTextAlignment(axis == 1 ? .leading : axis == 3 ? .trailing : .center)
              .frame(width: labelFrame.width, height: labelFrame.height)
              .position(x: labelFrame.midX, y: labelFrame.midY)
          }
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
      }

      HStack(spacing: 30) {
        legendItem(color: .blue, label: profile1.name)
        legendItem(color: .orange, label: profile2.name)
      }
    }
    .padding(20)
  }

  private func profilePolygon(values: [Double], geometry: RadarComparisonGeometry, color: Color) -> some View {
    let polygon = Path { path in
      for (axis, value) in values.enumerated() {
        let point = geometry.point(axis: axis, score: value)
        if axis == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
      path.closeSubpath()
    }
    return polygon.fill(color.opacity(0.15))
      .overlay(polygon.stroke(color.opacity(0.8), lineWidth: 2.5))
  }

  private func legendItem(color: Color, label: String) -> some View {
    HStack(spacing: 8) {
      Circle().fill(color).frame(width: 12, height: 12)
      Text(label)
        .font(.system(size: 13, weight: .medium))
        .lineLimit(1)
        .foregroundStyle(.primary)
    }
  }
}

// MARK: - Bar Comparison Chart

struct BarComparisonChart: View {
  let profile1: QuizProfile
  let profile2: QuizProfile

  var body: some View {
    let data = ComparisonScore.rows(profile1, profile2)
    VStack {
      Chart {
        ForEach(data) { item in
          // Profile 1 bars
          BarMark(
            x: .value("Category", item.category),
            y: .value("Value", item.value1)
          )
          .foregroundStyle(Color.blue.gradient)
          .position(by: .value("Profile", "Profile 1"))

          // Profile 2 bars
          BarMark(
            x: .value("Category", item.category),
            y: .value("Value", item.value2)
          )
          .foregroundStyle(Color.orange.gradient)
          .position(by: .value("Profile", "Profile 2"))
        }
      }
      .chartXAxis {
        AxisMarks(position: .bottom) { _ in
          AxisValueLabel()
        }
      }
      .chartYAxis {
        AxisMarks(position: .leading) { _ in
          AxisTick()
          AxisValueLabel()
        }
      }
      .chartLegend(position: .top, alignment: .center) {
        HStack(spacing: 20) {
          ForEach([(Color.blue, self.profile1.name), (Color.orange, self.profile2.name)], id: \.0) { color, label in
            HStack(spacing: 6) {
              Rectangle()
                .fill(color)
                .frame(width: 12, height: 12)
                .cornerRadius(2)

              Text(label)
                .font(.caption)
            }
          }
        }
        .padding(.top, 8)
      }
      .chartYScale(domain: 0...100)
      .frame(height: 300)
      .padding()
    }
  }
}

// MARK: - Line Comparison Chart

struct LineComparisonChart: View {
  let profile1: QuizProfile
  let profile2: QuizProfile

  var body: some View {
    let data = ComparisonScore.rows(profile1, profile2)
    VStack {
      Chart {
        // Profile 1 line
        ForEach(data) { item in
          LineMark(
            x: .value("Category", item.category),
            y: .value("Score", item.value1)
          )
          .foregroundStyle(Color.blue.gradient)
          .symbol(Circle().strokeBorder(lineWidth: 1))
          .interpolationMethod(.catmullRom)
        }
        .foregroundStyle(by: .value("Profile", "Profile 1"))
        .lineStyle(StrokeStyle(lineWidth: 3))

        // Profile 2 line
        ForEach(data) { item in
          LineMark(
            x: .value("Category", item.category),
            y: .value("Score", item.value2)
          )
          .foregroundStyle(Color.orange.gradient)
          .symbol(Circle().strokeBorder(lineWidth: 1))
          .interpolationMethod(.catmullRom)
        }
        .foregroundStyle(by: .value("Profile", "Profile 2"))
        .lineStyle(StrokeStyle(lineWidth: 3))
      }
      .chartXAxis {
        AxisMarks(position: .bottom) { _ in
          AxisValueLabel()
        }
      }
      .chartYAxis {
        AxisMarks(position: .leading) { _ in
          AxisTick()
          AxisValueLabel()
        }
      }
      .chartLegend(position: .top, alignment: .center) {
        HStack(spacing: 20) {
          ForEach([(Color.blue, self.profile1.name), (Color.orange, self.profile2.name)], id: \.0) { color, label in
            HStack(spacing: 6) {
              Rectangle()
                .fill(color)
                .frame(width: 12, height: 12)
                .cornerRadius(2)

              Text(label)
                .font(.caption)
            }
          }
        }
        .padding(.top, 8)
      }
      .chartYScale(domain: 0...100)
      .frame(height: 300)
      .padding()
    }
  }
}

// MARK: - Comparison Table View

struct ComparisonTableView: View {
  let profile1: QuizProfile
  let profile2: QuizProfile

  var body: some View {
    let data = ComparisonScore.rows(profile1, profile2)
    VStack(spacing: 0) {
      // Header
      HStack(spacing: 0) {
        ForEach(Array(["Parameter", profile1.name, profile2.name].enumerated()), id: \.offset) { _, header in
          Text(header)
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.blue)
        }
      }
      .cornerRadius(8)

      // Data rows
      ForEach(Array(data.enumerated()), id: \.element.id) { index, item in
        let row = [item.category, String(item.value1), String(item.value2)]
        HStack(spacing: 0) {
          ForEach(Array(row.enumerated()), id: \.offset) { _, value in
            Text(value)
              .font(.body)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 10)
              .background(index % 2 == 0 ? Color.gray.opacity(0.1) : Color.clear)
          }
        }
      }
    }
    .overlay(
      RoundedRectangle(cornerRadius: 8)
        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
    )
    .padding()
  }
}
