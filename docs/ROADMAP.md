# YouAI Roadmap

## Phase 0 — Repository and engineering foundation
- [x] Initialize repository documentation.
- [ ] Add Swift package, core models and unit tests.
- [ ] Add formatting, static checks and CI.
- [ ] Establish architecture decision records and contribution workflow.

## Phase 1 — Native macOS shell
- [ ] SwiftUI/AppKit app target.
- [ ] Floating mascot window with always-on-top behavior and menu bar access.
- [ ] Mascot states: idle, greeting, thinking, working, approval, success and error.
- [ ] Launch at login and graceful shutdown behavior.
- [ ] Chat panel and task timeline.

## Phase 2 — AI conversation
- [ ] Provider abstraction and secure Keychain settings.
- [ ] Verify FreeLLMAPI endpoint and protocol.
- [ ] Streaming text responses, cancellation and retry/error handling.
- [ ] Structured tool-call parsing and schema validation.

## Phase 3 — Safe local agent
- [ ] Tool registry and risk policy.
- [ ] Approval UI and immutable per-action approval records.
- [ ] App launching and basic file discovery/opening.
- [ ] Permission status UI and just-in-time macOS permission requests.

## Phase 4 — Desktop automation
- [ ] Accessibility-based UI inspection and interaction.
- [ ] Targeted Automation/Apple Events integrations.
- [ ] Browser and common app workflows.
- [ ] Robust waits, timeouts, retries and cancellation.

## Phase 5 — Voice
- [ ] Push-to-talk capture only.
- [ ] Visible recording indicator and microphone permission flow.
- [ ] Speech recognition and optional spoken responses.
- [ ] Tests for permission denial and interrupted recording.

## Phase 6 — Real workflows and hardening
- [ ] WhatsApp file-send workflow with recipient/content/attachment confirmation.
- [ ] Duplicate-action prevention and post-action verification.
- [ ] Security, privacy, accessibility and performance review.
- [ ] Package/sign/notarize strategy and installation guide.
- [ ] Full acceptance test on the user's M1 Mac.

## Definition of done

A phase is not complete because code was generated. It requires build success, automated tests, review of the diff, documented limitations and a reproducible verification procedure. macOS-only behavior must be tested on the target Mac before it is marked verified.
