import SwiftUI

struct ContentView: View {
    @ObservedObject var session: TerminalSession
    @ObservedObject var animation: ElasticAnimation
    let topInset: CGFloat
    let hasNotch: Bool
    let notchWidth: CGFloat
    let edgePadding: CGFloat

    var body: some View {
        ZStack {
            panelShape
                .fill(Color.black)

            VStack(spacing: 0) {
                TerminalView(terminalView: session.terminalView)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, topInset + 12)
                    .padding(.horizontal, 12 + edgePadding)
                    .padding(.bottom, (statusBarVisible ? 8 : 12) + edgePadding)

                if statusBarVisible {
                    statusBar
                        .padding(.horizontal, edgePadding)
                        .padding(.bottom, edgePadding)
                }
            }
            .opacity(animation.contentOpacity)
            .allowsHitTesting(animation.contentOpacity > 0.5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(panelShape)
        .overlay(
            panelShape
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .preferredColorScheme(.dark)
    }

    private var statusBarVisible: Bool {
        switch session.state {
        case .exited, .failed:
            return true
        case .idle, .running:
            return false
        }
    }

    @ViewBuilder
    private var statusBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            Text(statusMessage)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            Button("Restart Shell") {
                session.restart()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.05))
    }

    private var statusMessage: String {
        switch session.state {
        case .exited(let code):
            if let code {
                return "Shell exited with status \(code)."
            }
            return "Shell process terminated."
        case .failed(let message):
            return "Failed to start shell: \(message)"
        case .idle, .running:
            return ""
        }
    }

    private var panelShape: ElasticPanelShape {
        ElasticPanelShape(
            progress: animation.progress,
            hasNotch: hasNotch,
            topInset: topInset,
            notchWidth: notchWidth,
            edgePadding: edgePadding
        )
    }
}
