import Combine
import Foundation
import QuartzCore

@MainActor
final class ElasticAnimation: ObservableObject {
    static let openingDuration: TimeInterval = 0.72
    static let closingDuration: TimeInterval = 0.44

    @Published private(set) var progress: CGFloat = 0
    @Published private(set) var phase: AnimationPhase = .closed
    @Published private(set) var contentOpacity: CGFloat = 0

    private final class TimerHolder {
        let timer: DispatchSourceTimer

        init(timer: DispatchSourceTimer) {
            self.timer = timer
        }

        deinit {
            timer.cancel()
        }
    }

    private var timerHolder: TimerHolder?
    private var animationID: UInt64 = 0

    func open(
        animated: Bool = true,
        onReadyForFocus: @escaping @MainActor () -> Void = {},
        onCompleted: @escaping @MainActor () -> Void = {}
    ) {
        stopTimer()
        animationID &+= 1
        let currentID = animationID

        guard animated else {
            progress = 1
            contentOpacity = 1
            phase = .settled
            onReadyForFocus()
            onCompleted()
            return
        }

        let startProgress = max(0, min(progress, 1))
        let remainingFraction = max(0.25, Double(1 - startProgress))
        let duration = Self.openingDuration * remainingFraction
        let startTime = CACurrentMediaTime()
        var focusDelivered = false

        updatePhaseForOpening(elapsed: 0, duration: duration)

        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(8))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.animationID == currentID else { return }

                let elapsed = CACurrentMediaTime() - startTime
                let u = min(max(elapsed / duration, 0), 1)
                let sampled = Self.sampleOpeningProgress(at: u)
                let blended = startProgress + ((1 - startProgress) * sampled)

                self.progress = blended
                self.contentOpacity = Self.sampleOpeningContentOpacity(at: u)
                self.updatePhaseForOpening(elapsed: elapsed, duration: duration)

                if !focusDelivered, u >= 0.55 {
                    focusDelivered = true
                    onReadyForFocus()
                }

                if u >= 1 {
                    self.stopTimer()
                    self.progress = 1
                    self.contentOpacity = 1
                    self.phase = .settled
                    if !focusDelivered {
                        onReadyForFocus()
                    }
                    onCompleted()
                }
            }
        }
        self.timerHolder = TimerHolder(timer: timer)
        timer.resume()
    }

    func close(
        animated: Bool = true,
        onCompleted: @escaping @MainActor () -> Void = {}
    ) {
        stopTimer()
        animationID &+= 1
        let currentID = animationID

        guard animated else {
            progress = 0
            contentOpacity = 0
            phase = .closed
            onCompleted()
            return
        }

        let startProgress = max(0, progress)
        if startProgress <= 0.001 {
            progress = 0
            contentOpacity = 0
            phase = .closed
            onCompleted()
            return
        }

        let duration = Self.closingDuration * min(1, max(0.35, Double(startProgress)))
        let startTime = CACurrentMediaTime()
        let startOpacity = contentOpacity

        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(8))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.animationID == currentID else { return }

                let elapsed = CACurrentMediaTime() - startTime
                let u = min(max(elapsed / duration, 0), 1)

                let curve = Self.sampleClosingProgress(at: u)
                self.progress = startProgress * curve
                self.contentOpacity = startOpacity * Self.sampleClosingContentOpacity(at: u)
                self.phase = self.progress > 0.25 ? .expanding : .stretching

                if u >= 1 {
                    self.stopTimer()
                    self.progress = 0
                    self.contentOpacity = 0
                    self.phase = .closed
                    onCompleted()
                }
            }
        }
        self.timerHolder = TimerHolder(timer: timer)
        timer.resume()
    }

    private func updatePhaseForOpening(elapsed: TimeInterval, duration: TimeInterval) {
        if elapsed < min(0.16, duration * 0.24) {
            phase = .stretching
        } else if elapsed < duration * 0.92 {
            phase = .expanding
        } else {
            phase = .settled
        }
    }

    private func stopTimer() {
        timerHolder = nil
    }

    /// Underdamped spring curve over normalized time `u` in `0...1` with subtle overshoot (~5%) settling at `1.0`.
    static func sampleOpeningProgress(at u: Double) -> CGFloat {
        let t = min(max(u, 0), 1)
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }

        let zeta = 0.69
        let omegaN = 9.2
        let omegaD = omegaN * sqrt(1 - (zeta * zeta))

        func rawSpring(_ x: Double) -> Double {
            let decay = exp(-zeta * omegaN * x)
            let osc = cos(omegaD * x) + (zeta / sqrt(1 - (zeta * zeta))) * sin(omegaD * x)
            return 1 - (decay * osc)
        }

        let endValue = rawSpring(1.0)
        return CGFloat(rawSpring(t) / endValue)
    }

    static func sampleClosingProgress(at u: Double) -> CGFloat {
        let t = min(max(u, 0), 1)
        if t <= 0 { return 1 }
        if t >= 1 { return 0 }

        let eased = t < 0.5
            ? 4 * t * t * t
            : 1 - (pow(-2 * t + 2, 3) / 2)
        return CGFloat(1 - eased)
    }

    static func sampleOpeningContentOpacity(at u: Double) -> CGFloat {
        let t = min(max((u - 0.16) / 0.42, 0), 1)
        return CGFloat(t * t * (3 - (2 * t)))
    }

    static func sampleClosingContentOpacity(at u: Double) -> CGFloat {
        let t = min(max(u / 0.35, 0), 1)
        return CGFloat(1 - (t * t * (3 - (2 * t))))
    }
}
