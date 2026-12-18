# YouAI Roadmap

## Phase 0 — Repository and engineering foundation
- [x] Initialize repository documentation.
- [x] Add Swift package, core models and unit tests.
- [x] Add macOS XcodeGen project definition and CI workflow.
- [ ] Obtain a successful macOS CI run and review the generated Xcode project.
- [x] Add task-completion notification and speech announcement slice with lock-screen suppression and policy tests.
- [x] Route task-notification clicks to activate YouAI and open the chat window; target-Mac verification remains pending.
- [x] Persist a bounded, local task history and recover unfinished records as interrupted after relaunch.
- [x] Add a recent-task inbox in Settings with a confirmation-gated clear-history control.
- [x] Add a bounded in-memory FIFO task queue (up to five prompts) with remove/clear controls and sequential execution; queued prompts are not replayed after relaunch.
- [ ] Persist executable task checkpoints and safely resume eligible tasks after app relaunch.
- [ ] Add pause/resume/cancel controls for independently managed background tasks.
- [ ] Add post-action verification, idempotency keys and structured recovery.

## Phase 1 — Native macOS shell
- [x] SwiftUI/AppKit floating mascot panel.
- [x] Mascot task-state expressions.
- [x] Chat panel and in-memory task conversation.
- [x] Menu-bar controls.
- [x] Optional launch at login through SMAppService.
- [x] Animated expressive mascot avatar with mood-dependent animation.
- [x] Draggable/repositionable floating panel with saved window position.
- [x] Dedicated compact mascot-only launcher; chat opens in a separate window.
- [ ] Final visual polish and target-Mac interaction checks.
- [ ] Verify floating behavior across Spaces, full-screen apps and display changes on M1.

## Phase 2 — AI conversation
- [x] FreeLLMAPI Desktop Chat Completions client and configurable endpoint/model.
- [x] Keychain storage for the unified API key.
- [x] In-memory conversation context and basic function/tool-call decoding.
- [ ] Live verify endpoint, authentication, model routing and tool-calling compatibility.
- [x] Task cancellation with a persistent Stop control.
- [x] Bounded retry for transient network failures and HTTP 429/5xx responses.
- [ ] Streaming responses and richer timeout/recovery UX.
- [x] Opt-in encrypted local conversation history with Keychain-held AES-GCM key and user-controlled clear action.

## Phase 3 — Safe local agent
- [x] Core tool risk policy and explicit task lifecycle state machine.
- [x] Approval UI wired to app-launch, URL-open and file-open tools.
- [x] Local execution for launching installed apps and opening HTTP/HTTPS URLs.
- [x] User-selected folder access and filename search scoped to that folder.
- [x] Symlink-aware path policy with tests preventing scope escape.
- [x] Stop-current-task control for active tasks and approval-waiting tasks.
- [x] Minimal local action audit (tool, timestamp, outcome only; no user content or paths).
- [ ] General tool registry, versioned schemas and richer execution audit.
- [x] Approved text and PDF extraction from the user-selected folder with size limits.
- [ ] Image/OCR extraction, richer document formats and safe attachment preparation.
- [x] Accessibility permission status indicator and direct System Settings shortcut.
- [x] Permission status dashboard for Accessibility, Microphone, Speech Recognition and Automation with Settings shortcuts.
- [ ] Verify all permission prompts and denial/recovery flows on the target Mac.

## Phase 4 — Desktop automation
- [x] Basic Accessibility inspection of a user-selected running app.
- [x] Approved click and text-entry actions for accessible controls.
- [ ] Robust multi-step Accessibility automation, window targeting and recovery.
- [ ] Targeted Automation/Apple Events integrations.
- [x] Installed-app discovery by name for launch workflows.
- [x] Running-app listing and user-approved graceful quit requests.
- [ ] Browser and common app workflows.
- [x] Small allowlist of approved keyboard shortcuts for the selected app (Tab, Escape, Command+A, Command+V only).
- [x] Block generic Send/Envoyer/Submit clicks and Return/Space shortcuts until message-specific approval is implemented.
- [ ] Robust waits, timeouts, retries and window-change recovery.
- [ ] Prompt-injection boundaries for web pages and documents.

## Phase 5 — Voice
- [x] Push-to-talk capture only; no always-listening mode.
- [x] Visible recording indicator and permission descriptions.
- [ ] Verify microphone and Speech permission flows on macOS.
- [ ] Validate transcription quality for Arabic/Darija and English/French.
- [x] Optional spoken responses with language selection.
- [ ] Verify voice availability and pronunciation quality on the target Mac.

## Phase 6 — Real workflows and hardening
- [x] WhatsApp building blocks: installed-app discovery, approved local file-reference clipboard copy and approved allowlisted paste shortcut.
- [ ] Dedicated WhatsApp send workflow with verified recipient, attachment preview, exact message confirmation, separate final approval and post-send verification.
- [x] Duplicate side-effect blocking within a task.
- [ ] Post-action verification and recovery.
- [ ] Security, privacy, accessibility and performance review.
- [x] Reproducible unsigned macOS Release build and launch scripts.
- [ ] Package/sign/notarize strategy, DMG/installer and installation guide.
- [ ] Full acceptance test on the user's M1 Mac.

## Definition of done

A phase is not complete because code was generated. It requires build success, automated tests, review of the diff, documented limitations and a reproducible verification procedure. macOS-only behavior must be tested on the target Mac before it is marked verified.
