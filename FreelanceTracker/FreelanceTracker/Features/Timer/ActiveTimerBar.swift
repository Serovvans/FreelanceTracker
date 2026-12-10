import SwiftUI

/// Плавающая панель активного таймера над таб-баром. Видна на всех экранах.
struct ActiveTimerBar: View {
    @Environment(TimerService.self) private var timerService

    var body: some View {
        if let task = timerService.currentTask {
            HStack(spacing: 12) {
                Circle()
                    .fill(Color(hex: task.project?.colorHex ?? "#2D9CDB"))
                    .frame(width: 8, height: 8)

                VStack(alignment: .leading, spacing: 1) {
                    Text(task.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                    if let projectName = task.project?.name {
                        Text(projectName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                if timerService.isRunning {
                    TimelineView(.periodic(from: Date(), by: 1)) { context in
                        Text(formatTimer(timerService.displayedElapsed(now: context.date)))
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                    }
                } else {
                    Text("Пауза " + formatTimer(timerService.displayedElapsed()))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.orange)
                }

                Button {
                    if timerService.isRunning {
                        timerService.pause()
                    } else {
                        timerService.resume()
                    }
                } label: {
                    Image(systemName: timerService.isRunning ? "pause.fill" : "play.fill")
                        .font(.body.weight(.semibold))
                }
                .accessibilityLabel(timerService.isRunning ? "Пауза" : "Продолжить")

                Button {
                    timerService.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.red)
                }
                .accessibilityLabel("Стоп")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
            .padding(.horizontal, 12)
            .padding(.bottom, 2)
            .accessibilityIdentifier("activeTimerBar")
        }
    }
}
