# YouAI Roadmap

## Phase 0 — Repository and engineering foundation
- [x] Initialize repository documentation.
- [x] Add Swift package, core models and unit tests.
- [x] Add macOS XcodeGen project definition and CI workflow.
- [ ] Obtain a successful macOS CI run and review the generated Xcode project.

## Phase 1 — Native macOS shell
- [x] SwiftUI/AppKit floating mascot panel.
- [x] Mascot greeting, thinking, success and error expressions.
- [x] Chat panel and in-memory task conversation.
- [x] Optional launch at login through SMAppService.
- [ ] Final visual polish, menu-bar controls and idle/sleep behavior.
- [ ] Verify floating behavior across Spaces, full-screen apps and display changes on M1.

## Phase 2 — AI conversation
- [x] Local FreeLLMAPI Responses API client and configurable endpoint/model.
- [x] In-memory conversation context.
- [ ] Live verify FreeLLMAPI endpoint, model routing and response parsing.
- [ ] Streaming responses, cancellation and retry/error handling.
- [ ] Verify structured tool-calling support before enabling model-directed execution.

## Phase 3 — Safe local agent
- [x] Core tool risk policy and approval requirement rules.
- [x] Explicit task lifecycle state machine and unit tests.
- [ ] Tool registry, schemas and local execution.
- [ ] Approval UI and immutable per-action approval records.
- [ ] App launching and user-authorized file discovery/opening.
- [ ] Permission status UI and just-in-time macOS permission requests.

## Phase 4 — Desktop automation
- [ ] Accessibility-based UI inspection and interaction.
- [ ] Targeted Automation/Apple Events integrations.
- [ ] Browser and common app workflows.
- [ ] Robust waits, timeouts, retries and cancellation.

## Phase 5 — Voice
- [x] Push-to-talk capture only; no always-listening mode.
- [x] Visible recording indicator and permission descriptions.
- [ ] Verify microphone and Speech permission flows on macOS.
- [ ] Validate transcription quality for Arabic/Darija and English/French.
- [ ] Optional spoken responses.

## Phase 6 — Real workflows and hardening
- [ ] WhatsApp file-send workflow with recipient/content/attachment confirmation.
- [ ] Duplicate-action prevention and post-action verification.
- [ ] Security, privacy, accessibility and performance review.
- [ ] Package/sign/notarize strategy and installation guide.
- [ ] Full acceptance test on the user's M1 Mac.

## Definition of done

A phase is not complete because code was generated. It requires build success, automated tests, review of the diff, documented limitations and a reproducible verification procedure. macOS-only behavior must be tested on the target Mac before it is marked verified.
