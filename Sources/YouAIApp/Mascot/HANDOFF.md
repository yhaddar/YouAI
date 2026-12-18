# YouAI Robot-Cat Mascot

A self-contained, flat-vector SwiftUI mascot for macOS 14 and later. All artwork is drawn with SwiftUI shapes and paths; there are no image assets or third-party dependencies in the component.

## Public API

Minimum deployment target: **macOS 14.0**. Source syntax is compatible with Swift 5.9+; the current YouAI project is configured for Swift 6.

~~~swift
public enum AssistantState: String, CaseIterable, Equatable, Sendable {
    case idle, listening, thinking, working, speaking
    case notifying, waiting, done, error
}

public struct AssistantMascot: View {
    public init(
        state: AssistantState,
        size: CGFloat = 200,
        bubbleText: String? = nil,
        audioLevel: Float? = nil,
        onMouthTap: (() -> Void)? = nil,
        onFinished: (() -> Void)? = nil
    )
}

public struct MascotMenuBarIcon: View {
    public init(state: AssistantState)

    @MainActor
    public static func nsImage(for state: AssistantState) -> NSImage
}
~~~

The host owns the state. The mascot does not make state transitions itself. onFinished is called once, 1.5 seconds after entering done; it is not called for notifying. error does not call onFinished.

## Files

- AssistantState.swift — public state enum and accessibility descriptions.
- MascotPalette.swift — light/dark, state-specific colors.
- MascotShapes.swift — reusable ear, eye, mouth, wave, ring and sparkle paths.
- AssistantMascot.swift — 200 × 200 composition, timeline-driven state motion, accessibility and mouth hit target.
- MascotBubble.swift — notification speech bubble; intentionally overflows the mascot bounds.
- MascotMenuBarIcon.swift — static monochrome 18-point icon and NSImage renderer.
- MascotPreview.swift — state picker, appearance switch, auto-play, notification and audio-level demos.
- HANDOFF.md — this integration and behavior guide.

## State mapping

Recommended host mapping:

| Host event | Mascot state |
|---|---|
| Request received / user starts speaking | listening |
| Model running / planning | thinking |
| A search tool is being prepared or executed | searching |
| Local computer action running | working |
| Waiting for user approval | waiting |
| Response streaming / TTS speaking | speaking |
| Incoming message or alert announced aloud | notifying, with bubbleText |
| Task successfully finished | done |
| Task failed | error |
| No active work | idle |

### State priority and debounce

- Avoid presenting transient states for less than **400 ms**. Debounce rapid model updates before passing them to the view.
- working has priority over thinking; do not flash between them while a local action is running.
- notifying interrupts every state except error. The host should remember the previous state and restore it when the announcement ends.
- done and error are terminal visual feedback. The recommended host policy is to return to idle after 1.5 seconds (the component's onFinished callback is emitted after 1.5 seconds for done; the host can schedule the same policy for error).
- waiting remains visible until the user approves, rejects or cancels.
- notifying remains visible until the host changes state. The component does not time out the announcement and does not call onFinished for it.

## Audio-driven mouth

Pass audioLevel in the inclusive range **0...1** while the TTS engine is speaking. A useful mapping is the normalized short-window RMS amplitude or a smoothed voice-activity envelope. Update it at approximately **30 Hz**; clamp values to 0...1 before passing them in. The component applies a short ease-out smoothing and maps the level to a mouth vertical scale of 0.25 + 0.75 × level.

When audioLevel is nil, speaking and notifying use the built-in mouth animation. Only supply a live level while in one of those two states.

## Layout and visibility

- The drawing uses a 200 × 200 coordinate system and scales uniformly to the requested size.
- The speech bubble is a SwiftUI overlay and does not contribute to the nominal layout size. It can extend above and to the right; the host should reserve breathing room in those directions and must not clip the mascot container.
- The timeline is paused when SwiftUI calls onDisappear, when Reduce Motion is enabled, and after finite terminal feedback completes.
- Reduce Motion uses static state poses, without repeating motion loops.
- The component has a mouth-only tap target at design coordinates x=74...126 and y=106...142. The optional callback is useful for a small interaction or accessibility affordance; it does not change state.

## Menu bar notes

- MascotMenuBarIcon(state:) is an 18-point-high, monochrome SwiftUI view. Its state variants differ by facial geometry rather than color.
- For an NSStatusItem, call MascotMenuBarIcon.nsImage(for:) on the main actor and assign the returned image to the status item's button. Re-render only when the state changes. The renderer uses a 2× scale and marks the result as a template image.
- For MenuBarExtra, place MascotMenuBarIcon(state:) in the label closure; SwiftUI handles template-style rendering in the menu-bar environment.
- The menu-bar view has no animation timeline, so it does not continuously redraw while idle. A host that adds its own animation should cap it at 30 fps or lower.

## Icon asset

The companion AssistantIcon.imageset/assistant.svg is a static, flat-vector robot-cat brand mark for the existing app launcher/icon view. The animated component itself remains independent and asset-free. The SVG is an app asset, not a dependency of AssistantMascot.

## Known limitations and assumptions

The mascot is wired into the floating assistant and follows ChatViewModel task state: planning, search-tool activity, local execution, approval waits, success, failure, cancellation, push-to-talk recording and spoken announcements. Both the floating launcher and expanded header render AssistantMascot. Task-completion speech drives the speaking pose and notification bubble; the menu-bar glyph remains a static icon.
- State ownership, notification audio, TTS capture, approval flow and previous-state restoration belong to the host.
- The live audio envelope is a visual proxy, not phoneme-level lip synchronization. Current host integration uses the built-in speaking mouth motion; it does not yet feed live microphone/TTS RMS amplitude into `audioLevel`.
- The current menu-bar icon is static per state. It does not animate blink or listening pulses.
- A static AssistantIcon asset cannot reflect the current runtime state; use AssistantMascot in the app UI for animated expressions.
- The notification bubble truncates after two lines and does not measure or reposition itself against screen edges. The host is responsible for placement near screen boundaries.
- The requested ring and sparkles are simplified vector effects to keep rendering inexpensive at small sizes.

## Please verify when compiling

This environment cannot run Xcode or compile the SwiftUI sources. The implementation uses public macOS 14-era APIs; verify these points in the target Xcode toolchain:

1. TimelineView(.animation(minimumInterval:paused:)) pause behavior while the containing view is hidden.
2. ImageRenderer.nsImage availability and template-image behavior for the target NSStatusItem appearance.
3. The #Preview macro with the project's Xcode version and Swift 6 concurrency checks.
4. The two-parameter .onChange(of:) closure and Task.sleep(nanoseconds:) under the project's strict concurrency settings.
5. Visual alignment of the custom bubble tail and the 200 × 200 drawing at 22-point and 300-point display sizes.

No force unwraps, third-party packages, image dependencies or manually scheduled repeating timers are used.
