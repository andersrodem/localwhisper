import SwiftUI

struct RecordingOverlay: View {
    @EnvironmentObject var appState: AppState
    @State private var elapsed: TimeInterval = 0
    @State private var timer: Timer?
    @State private var startDate = Date()

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(.red).frame(width: 8, height: 8)
                .modifier(PulseEffect())

            if appState.state == .recording {
                // Single horizontal VU bar
                VUBar(level: appState.audioLevel)
                    .frame(height: 16)

                Text(fmt(elapsed))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, alignment: .trailing)
            } else {
                ProgressView().scaleEffect(0.6)
                Text("Transcribing...")
                    .font(.system(size: 13, weight: .medium))
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(width: 300, height: 44)
        .background(.ultraThinMaterial, in: Capsule())
        .onAppear { startDate = Date(); elapsed = 0; startTimer() }
        .onDisappear { stopTimer() }
    }

    private func startTimer() {
        stopTimer()
        let s = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            DispatchQueue.main.async { elapsed = Date().timeIntervalSince(s) }
        }
    }
    private func stopTimer() { timer?.invalidate(); timer = nil }
    private func fmt(_ t: TimeInterval) -> String {
        String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)
    }
}

// MARK: - Simple horizontal VU bar

struct VUBar: View {
    let level: Float

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Track
                Capsule()
                    .fill(.primary.opacity(0.08))

                // Fill
                Capsule()
                    .fill(.primary.opacity(0.7))
                    .frame(width: max(4, geo.size.width * CGFloat(min(level, 1))))
            }
        }
    }
}

struct PulseEffect: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .opacity(on ? 0.3 : 1)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { on = true }
            }
    }
}
