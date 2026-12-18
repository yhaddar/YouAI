import SwiftUI

/// A self-contained, vector-drawn robot-cat mascot for macOS 14+.
///
/// The host owns state. All artwork is drawn in a 200 × 200 design space
/// and uniformly scaled to size. The optional speech bubble is an overlay
/// and intentionally extends beyond the view's nominal bounds.
public struct AssistantMascot: View {
    public let state: AssistantState
    public var size: CGFloat
    public var bubbleText: String?
    public var audioLevel: Float?
    public var onMouthTap: (() -> Void)?
    public var onFinished: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false
    @State private var timelineActive = true
    @State private var stateStartedAt = Date()
    @State private var smoothedAudioLevel: Float = 0

    public init(
        state: AssistantState,
        size: CGFloat = 200,
        bubbleText: String? = nil,
        audioLevel: Float? = nil,
        onMouthTap: (() -> Void)? = nil,
        onFinished: (() -> Void)? = nil
    ) {
        self.state = state
        self.size = max(1, size)
        self.bubbleText = bubbleText
        self.audioLevel = audioLevel.map { min(1, max(0, $0)) }
        self.onMouthTap = onMouthTap
        self.onFinished = onFinished
    }

    private var palette: MascotPalette {
        MascotPalette(state: state, colorScheme: colorScheme)
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isVisible || reduceMotion || !timelineActive)) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(stateStartedAt))
            let motion = MascotMotion(
                state: state,
                time: elapsed,
                audioLevel: audioLevel == nil ? nil : smoothedAudioLevel,
                reduceMotion: reduceMotion
            )

            mascotDrawing(motion: motion)
                .frame(width: 200, height: 200)
                .scaleEffect(size / 200, anchor: .topLeading)
                .frame(width: size, height: size, alignment: .topLeading)
                .overlay(alignment: .topTrailing) {
                    if state == .notifying, let bubbleText, !bubbleText.isEmpty {
                        MascotBubble(text: bubbleText, size: size, palette: palette)
                            .transition(
                                .asymmetric(
                                    insertion: reduceMotion
                                        ? .opacity
                                        : .scale(scale: 0.6, anchor: .bottomLeading).combined(with: .opacity),
                                    removal: .opacity.animation(.easeOut(duration: 0.2))
                                )
                            )
                            .offset(x: size * 0.07, y: -size * 0.10)
                            .zIndex(5)
                    }
                }
            .animation(
                reduceMotion
                ? .easeOut(duration: 0.15)
                : .spring(response: 0.4, dampingFraction: 0.7),
                value: state
            )
            .animation(.easeInOut(duration: 0.4), value: palette.accent)
            .animation(.easeInOut(duration: 0.4), value: colorScheme)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .onAppear {
            isVisible = true
            stateStartedAt = Date()
            smoothedAudioLevel = audioLevel ?? 0
            timelineActive = state.hasRepeatingMotion || state == .done || state == .error
        }
        .onDisappear {
            isVisible = false
        }
        .onChange(of: state) { _, newState in
            withAnimation(
                reduceMotion
                ? .easeOut(duration: 0.15)
                : .spring(response: 0.4, dampingFraction: 0.7)
            ) {
                stateStartedAt = Date()
                smoothedAudioLevel = audioLevel ?? 0
                timelineActive = newState.hasRepeatingMotion || newState == .done || newState == .error
            }
        }
        .onChange(of: audioLevel) { _, newValue in
            withAnimation(.easeOut(duration: 0.08)) {
                smoothedAudioLevel = min(1, max(0, newValue ?? 0))
            }
        }
        .task(id: state) {
            guard state == .done || state == .error else { return }
            timelineActive = true
            let duration: UInt64 = state == .done ? 1_500_000_000 : 550_000_000
            try? await Task.sleep(nanoseconds: duration)
            guard !Task.isCancelled else { return }
            timelineActive = false
            if state == .done {
                onFinished?()
            }
        }
    }

    private var accessibilityLabel: String {
        if state == .notifying, let bubbleText, !bubbleText.isEmpty {
            return "YouAI robot cat, \(state.accessibilityDescription): \(bubbleText)"
        }
        return "YouAI robot cat, \(state.accessibilityDescription)"
    }

    @ViewBuilder
    private func mascotDrawing(motion: MascotMotion) -> some View {
        ZStack {
            if state == .waiting, motion.ringScale > 0 {
                MascotRingShape()
                    .stroke(palette.accent.opacity(motion.ringOpacity), lineWidth: 1.5)
                    .frame(width: 140, height: 140)
                    .scaleEffect(motion.ringScale)
                    .position(x: 100, y: 98)
            }

            if state == .notifying && !reduceMotion && motion.time < 1.3 {
                ForEach(0..<2, id: \.self) { index in
                    let delay = Double(index) * 0.3
                    let rawPhase = (motion.time - delay) / 1.0
                    let phase = max(0, min(1, rawPhase))
                    MascotRingShape()
                        .stroke(palette.accent.opacity(rawPhase < 0 ? 0 : 0.6 * (1 - phase)), lineWidth: 1.5)
                        .frame(width: 140, height: 140)
                        .scaleEffect(0.8 + 0.6 * phase)
                        .position(x: 100, y: 98)
                }
            }

            MascotEarShape(isLeft: true)
                .fill(palette.accent)
                .frame(width: 34, height: 36)
                .scaleEffect(y: motion.earScale, anchor: .bottom)
                .rotationEffect(.degrees(motion.earRotation))
                .position(x: 73, y: 56)

            MascotEarShape(isLeft: false)
                .fill(palette.accent)
                .frame(width: 34, height: 36)
                .scaleEffect(y: motion.earScale, anchor: .bottom)
                .rotationEffect(.degrees(-motion.earRotation))
                .position(x: 127, y: 56)

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(palette.accent)
                .frame(width: 60, height: 30)
                .position(x: 100, y: 151 + motion.bodyOffset)

            Path { path in
                path.move(to: CGPoint(x: 100, y: 56))
                path.addLine(to: CGPoint(x: 100, y: 40))
            }
            .stroke(palette.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Circle()
                .fill(palette.accent)
                .frame(width: 10, height: 10)
                .scaleEffect(motion.antennaScale)
                .opacity(motion.antennaOpacity)
                .position(x: 100, y: 35)

            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .fill(palette.headFill)
                .frame(width: 104, height: 86)
                .overlay {
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .stroke(palette.accent, lineWidth: 3)
                }
                .position(x: 100, y: 99)

            if state == .listening && !reduceMotion {
                MascotSoundWaveShape(side: -1)
                    .stroke(palette.accent.opacity(motion.waveOpacity), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 14, height: 34)
                    .position(x: 35, y: 99)
                MascotSoundWaveShape(side: -1)
                    .stroke(palette.accent.opacity(motion.waveOpacity * 0.65), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 24, height: 48)
                    .position(x: 25, y: 99)
                MascotSoundWaveShape(side: 1)
                    .stroke(palette.accent.opacity(motion.waveOpacity), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 14, height: 34)
                    .position(x: 165, y: 99)
                MascotSoundWaveShape(side: 1)
                    .stroke(palette.accent.opacity(motion.waveOpacity * 0.65), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 24, height: 48)
                    .position(x: 175, y: 99)
            }

            eyeView(isLeft: true, motion: motion)
            eyeView(isLeft: false, motion: motion)

            ZStack {
                mouthView(motion: motion)
                    .scaleEffect(x: motion.mouthScaleX, y: motion.mouthScaleY)
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { onMouthTap?() }
            }
            .frame(width: 52, height: 36)
            .position(x: 100, y: 124)

            if state == .thinking || state == .searching {
                thinkingDots(motion: motion)
            }
            if state == .working {
                workingParticles(motion: motion)
            }
            if state == .done {
                doneSparkles(motion: motion)
            }
        }
        .frame(width: 200, height: 200)
        .offset(y: motion.verticalOffset)
        .offset(x: motion.horizontalOffset)
        .rotationEffect(.degrees(motion.headTilt), anchor: UnitPoint(x: 0.5, y: 0.80))
    }

    @ViewBuilder
    private func eyeView(isLeft: Bool, motion: MascotMotion) -> some View {
        let x: CGFloat = isLeft ? 80 : 120
        let eyeOffset = motion.eyeOffset
        Group {
            switch motion.eyeStyle {
            case .happy:
                MascotHappyEyeShape()
                    .stroke(palette.text, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 20, height: 14)
            case .cross:
                MascotCrossEyeShape()
                    .stroke(palette.text, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 14, height: 14)
            case .normal:
                Ellipse().fill(palette.text).frame(width: 16, height: 22)
            }
        }
        .scaleEffect(x: motion.eyeScaleX, y: motion.eyeScaleY)
        .offset(x: eyeOffset.width, y: eyeOffset.height)
        .position(x: x, y: 90)
    }

    @ViewBuilder
    private func mouthView(motion: MascotMotion) -> some View {
        switch motion.mouthStyle {
        case .smile:
            MascotMouthShape(style: .smile)
                .stroke(palette.text, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        case .openO:
            Ellipse().fill(palette.text).frame(width: 16, height: 20).offset(y: -1)
        case .wavy:
            MascotMouthShape(style: .wavy)
                .stroke(palette.text, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        case .teeth:
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(palette.headFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(palette.text, lineWidth: 4)
                }
                .overlay {
                    HStack(spacing: 6.5) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle()
                                .fill(palette.text)
                                .frame(width: 1.5, height: 7)
                        }
                    }
                }
                .frame(width: 34, height: 15)
                .overlay(alignment: .center) {
                    if motion.chewLine {
                        Rectangle().fill(palette.text).frame(height: 1.5).padding(.horizontal, 2)
                    }
                }
                .offset(y: -1.5)
        case .talk:
            Ellipse()
                .fill(palette.text)
                .frame(width: 28, height: 22)
                .overlay(alignment: .bottom) {
                    Ellipse().fill(palette.tongue).frame(width: 14, height: 7).offset(y: -1)
                }
                .offset(y: -1)
        case .frown:
            MascotMouthShape(style: .frown)
                .stroke(palette.text, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        case .grin:
            ZStack {
                MascotMouthShape(style: .grin).fill(palette.text)
                RoundedRectangle(cornerRadius: 2).fill(palette.headFill).frame(width: 34, height: 7).offset(y: -8)
                Ellipse().fill(palette.tongue).frame(width: 16, height: 7).offset(y: 9)
            }
        case .sad:
            MascotMouthShape(style: .sad)
                .stroke(palette.text, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
    }

    private func thinkingDots(motion: MascotMotion) -> some View {
        ZStack {
            Circle().fill(palette.accent).frame(width: 6, height: 6).opacity(motion.dotOpacity(0))
                .position(x: 152, y: 46)
            Circle().fill(palette.accent).frame(width: 8, height: 8).opacity(motion.dotOpacity(1))
                .position(x: 164, y: 36)
            Circle().fill(palette.accent).frame(width: 10, height: 10).opacity(motion.dotOpacity(2))
                .position(x: 178, y: 24)
        }
    }

    private func workingParticles(motion: MascotMotion) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                let phase = (motion.time / 1.4 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
                RoundedRectangle(cornerRadius: 2)
                    .fill(palette.accent)
                    .frame(width: 8, height: 8)
                    .opacity(1 - phase)
                    .offset(y: -36 * phase)
                    .position(x: [62.0, 100.0, 138.0][index], y: 151)
            }
        }
    }

    private func doneSparkles(motion: MascotMotion) -> some View {
        ZStack {
            sparkle(at: CGPoint(x: 34, y: 69), delay: 0, motion: motion)
            sparkle(at: CGPoint(x: 166, y: 65), delay: 0.15, motion: motion)
            sparkle(at: CGPoint(x: 168, y: 138), delay: 0.30, motion: motion)
        }
    }

    private func sparkle(at point: CGPoint, delay: Double, motion: MascotMotion) -> some View {
        let progress = motion.reduceMotion ? 1 : max(0, min(1, (motion.time - delay) / 0.25))
        return MascotSparkleShape()
            .stroke(palette.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 14, height: 14)
            .scaleEffect(progress)
            .opacity(progress)
            .position(point)
    }
}

private struct MascotMotion {
    enum EyeStyle { case normal, happy, cross }

    let eyeStyle: EyeStyle
    let mouthStyle: MascotMouthStyle
    let eyeScaleX: CGFloat
    let eyeScaleY: CGFloat
    let eyeOffset: CGSize
    let earScale: CGFloat
    let earRotation: Double
    let bodyOffset: CGFloat
    let verticalOffset: CGFloat
    let horizontalOffset: CGFloat
    let headTilt: Double
    let antennaScale: CGFloat
    let antennaOpacity: Double
    let waveOpacity: Double
    let mouthScaleX: CGFloat
    let mouthScaleY: CGFloat
    let ringScale: CGFloat
    let ringOpacity: Double
    let chewLine: Bool
    let time: Double
    let reduceMotion: Bool

    init(state: AssistantState, time: Double, audioLevel: Float?, reduceMotion: Bool) {
        self.time = time
        self.reduceMotion = reduceMotion
        let t = max(0, time)
        let blinkPhase = t.truncatingRemainder(dividingBy: 4.0)
        let supportsBlink = state == .idle || state == .speaking || state == .notifying
        let blink = supportsBlink && !reduceMotion && blinkPhase < 0.12
        let talk = Self.talkScale(at: t)

        var eye: EyeStyle = .normal
        var mouth: MascotMouthStyle = .smile
        var eyeX: CGFloat = 1
        var eyeY: CGFloat = blink ? 0.1 : 1
        var eyeShift = CGSize.zero
        var earY: CGFloat = 1
        var earAngle = 0.0
        var bodyY: CGFloat = 0
        var y: CGFloat = 0
        var x: CGFloat = 0
        var tilt = 0.0
        var bulbScale: CGFloat = 1
        var bulbAlpha = 1.0
        let soundAlpha = 0.2 + 0.8 * (0.5 + 0.5 * sin(t * .pi * 2))
        var mouthX: CGFloat = 1
        var mouthY: CGFloat = 1
        var ringS: CGFloat = 0
        var ringA = 0.0
        var chew = false

        if !reduceMotion {
            switch state {
            case .idle:
                bodyY = 3 * sin(t * .pi * 2 / 3)
            case .listening:
                earY = 1.3
                eyeX = 1.2
                eyeY = 1.2
                mouth = .openO
            case .thinking:
                mouth = .wavy
                eyeShift = CGSize(width: 6 * sin(t * .pi * 2 / 2.4), height: -6)
            case .searching:
                mouth = .openO
                eyeShift = CGSize(width: 9 * sin(t * .pi * 2 / 1.1), height: -2)
                earAngle = 5 * sin(t * .pi * 2 / 0.7)
            case .working:
                mouth = .teeth
                eyeY = 0.55
                bodyY = 2.5 * sin(t * .pi * 2 / 0.6)
                chew = t.truncatingRemainder(dividingBy: 0.6) < 0.3
                bulbAlpha = t.truncatingRemainder(dividingBy: 0.5) < 0.25 ? 1 : 0.25
            case .speaking:
                mouth = .talk
                mouthX = talk.width
                mouthY = audioLevel.map { CGFloat(0.25 + 0.75 * $0) } ?? talk.height
                earAngle = 6 * sin(t * .pi * 2 / 0.8)
                bulbAlpha = t.truncatingRemainder(dividingBy: 0.45) < 0.225 ? 1 : 0.25
            case .notifying:
                let intro = min(1, t / 0.8)
                y = t < 0.4
                    ? -14 * sin(t / 0.4 * .pi / 2)
                    : -4 - 10 * (1 - min(1, (t - 0.4) / 0.4))
                earY = t < 0.8 ? 1.45 - 0.35 * intro : 1.1
                eyeX = t < 0.8 ? 1.2 : 1
                eyeY = t < 0.8 ? 1.2 : (blink ? 0.1 : 1)
                mouth = .talk
                mouthX = talk.width
                mouthY = audioLevel.map { CGFloat(0.25 + 0.75 * $0) } ?? talk.height
                bodyY = 2 * sin(t * .pi * 2 / 1.2)
                bulbAlpha = t < 0.78
                    ? (t.truncatingRemainder(dividingBy: 0.26) < 0.16 ? 1 : 0.2)
                    : (t.truncatingRemainder(dividingBy: 0.45) < 0.225 ? 1 : 0.25)
                bulbScale = t < 0.78
                    ? (t.truncatingRemainder(dividingBy: 0.26) < 0.16 ? 1.2 : 1)
                    : 1
                ringS = 0.8 + 0.6 * (t.truncatingRemainder(dividingBy: 1.0))
                ringA = 0.6 * (1 - t.truncatingRemainder(dividingBy: 1.0))
            case .waiting:
                mouth = .frown
                eyeX = 1.15
                eyeY = 1.15
                eyeShift = CGSize(width: 2, height: 3)
                tilt = -9
                ringS = 0.8 + 0.5 * (t.truncatingRemainder(dividingBy: 2.2) / 2.2)
                ringA = 0.6 * (1 - t.truncatingRemainder(dividingBy: 2.2) / 2.2)
            case .done:
                eye = .happy
                mouth = .grin
                y = t < 0.45
                    ? -16 * sin(t / 0.45 * .pi / 2)
                    : -6 - 10 * exp(-(t - 0.45) * 8)
            case .error:
                eye = .cross
                mouth = .sad
                x = 8 * sin(t * .pi * 4) * max(0, 1 - t / 0.5)
            }
        } else {
            switch state {
            case .listening: eyeX = 1.2; eyeY = 1.2; earY = 1.3; mouth = .openO
            case .thinking: mouth = .wavy; eyeShift = CGSize(width: 0, height: -6)
            case .searching: mouth = .openO; eyeShift = CGSize(width: 5, height: -2)
            case .working: mouth = .teeth; eyeY = 0.55
            case .speaking:
                mouth = .talk
            case .notifying:
                mouth = .talk
                earY = 1.1
                eyeX = 1.2
                eyeY = 1.2
            case .waiting:
                mouth = .frown
                eyeX = 1.15
                eyeY = 1.15
                tilt = -9
                ringS = 1
                ringA = 0.35
            case .done:
                eye = .happy
                mouth = .grin
            case .error: eye = .cross; mouth = .sad
            case .idle: mouth = .smile
            }
        }

        eyeStyle = eye
        mouthStyle = mouth
        eyeScaleX = eyeX
        eyeScaleY = eyeY
        eyeOffset = eyeShift
        earScale = earY
        earRotation = earAngle
        bodyOffset = bodyY
        verticalOffset = y
        horizontalOffset = x
        headTilt = tilt
        antennaScale = bulbScale
        antennaOpacity = bulbAlpha
        waveOpacity = reduceMotion ? 0.55 : soundAlpha
        mouthScaleX = mouthX
        mouthScaleY = mouthY
        ringScale = ringS
        ringOpacity = ringA
        chewLine = chew
    }

    func dotOpacity(_ index: Int) -> Double {
        guard !reduceMotion else { return 1 }
        let phase = (time - Double(index) * 0.25).truncatingRemainder(dividingBy: 1.2)
        return max(0.15, min(1, phase < 0.6 ? phase / 0.6 : (1.2 - phase) / 0.6))
    }

    private static func talkScale(at time: Double) -> (width: CGFloat, height: CGFloat) {
        let keyframes: [(CGFloat, CGFloat)] = [
            (1, 0.25), (1.1, 1), (0.8, 0.45), (1, 0.95),
            (0.9, 0.3), (1.15, 1), (0.85, 0.55), (1, 0.85)
        ]
        let phase = (time.truncatingRemainder(dividingBy: 0.9) / 0.9) * Double(keyframes.count)
        let index = Int(phase) % keyframes.count
        let next = (index + 1) % keyframes.count
        let fraction = CGFloat(phase - floor(phase))
        return (
            keyframes[index].0 + (keyframes[next].0 - keyframes[index].0) * fraction,
            keyframes[index].1 + (keyframes[next].1 - keyframes[index].1) * fraction
        )
    }
}
