import Charts
import SwiftUI

struct MoodTrendChart: View {
    let points: [MoodDayAggregate]
    var accent: Color
    var chartMood: Color
    var chartEnergy: Color

    var body: some View {
        Group {
            if points.count < 2 {
                VStack(spacing: 10) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.largeTitle)
                        .foregroundStyle(accent.opacity(0.5))
                    Text("Нужно чуть больше дней с отметками — график настроения и энергии появится здесь.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                Chart(points) { p in
                    AreaMark(
                        x: .value("День", p.day, unit: .day),
                        y: .value("Настроение", p.moodAvg)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [chartMood.opacity(0.45), chartMood.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    AreaMark(
                        x: .value("День", p.day, unit: .day),
                        y: .value("Энергия", p.energyAvg)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [chartEnergy.opacity(0.5), chartEnergy.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: 1...5)
                .chartXAxis {
                    let step = max(1, points.count / 5)
                    AxisMarks(values: .stride(by: .day, count: step)) { _ in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .chartYAxis {
                    AxisMarks(values: [1, 2, 3, 4, 5]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let n = value.as(Int.self) {
                                Text(emojiAxis(n))
                            }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
    }

    private func emojiAxis(_ level: Int) -> String {
        switch level {
        case 1: return "1 😔"
        case 2: return "2 😐"
        case 3: return "3 🙂"
        case 4: return "4 😊"
        default: return "5 ✨"
        }
    }
}
