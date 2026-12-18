# User-requested feature set

This document consolidates the user's explicit follow-up requirements for the desktop assistant. A checkbox is not considered complete until its acceptance criteria pass; source code alone is not runtime verification.

## Implemented in the current branch (runtime verification still required)

- [x] English-only assistant conversation and greeting.
- [x] Any OpenAI-compatible Chat Completions endpoint, configurable model and endpoint, API key stored in macOS Keychain.
- [x] Opening and configuring the app without an API key; the missing-key error appears only when the user sends a message.
- [x] Settings window with Close and Hide controls.
- [x] Chat returns to the newest message when reopened and auto-scrolls when messages arrive.
- [x] Maroon visual theme and the supplied AssistantIcon asset used by the floating mascot and menu-bar item; product name removed from primary UI labels.
- [x] Animated mascot with greeting, thinking, working, approval, success, idle and error states.
- [x] Push-to-talk voice input; no always-listening microphone.
- [x] Optional spoken assistant responses and selectable automatic, Darija, French and English speech language.
- [x] Launch-at-login preference.
- [x] Background continuation while the panel is collapsed or another app is active, as long as the app process remains running in the active logged-in macOS session.
- [x] Task-completion notification and spoken summary preferences, with suppression while the screen is locked or the macOS user session is inactive.
- [x] Bounded FIFO queue (five waiting prompts), encrypted queued-prompt persistence, and encrypted task-history inbox. On relaunch, queued prompts wait for an explicit Start action; they are never auto-run. Removal and clearing are persisted.
- [x] Persist conservative resume-safety metadata and bounded typed step checkpoints with schema version, sequence, opaque tool-call ID, action name, stable local correlation UUID, phase and timestamps. Checkpoints exclude tool arguments, message bodies, recipients, file paths, document contents and stale Accessibility IDs; in-flight steps become uncertain after relaunch and are never replayed.
- [x] Contact lookup and an exact-contact/exact-number approval before the macOS calling-app handoff.
- [x] Downloads is the default filename-search scope; matching normalizes spaces, punctuation and underscores, and access failures are reported instead of silently returning zero results.

## Still required

### Proactive task completion
- [x] Add a task-specific “Open Result” notification action that opens the assistant and scrolls to the matching task response in chat.
- [x] Add typed result actions for validated HTTP(S) URLs and authorized local files. The notification carries an opaque in-memory action ID; selecting Open Result opens that URL or reveals that exact file in Finder. After app restart, it safely falls back to the matching chat result.
- [x] Keep notification previews generic; speak the detailed summary only in the active unlocked session (runtime lock/session behavior still requires target-M1 verification).
- [ ] Verify completion notifications and speech on the target M1 Mac, including lock, unlock, fast user switching and permission-denied cases.

### WhatsApp message and attachment workflow
- [x] Stage an exact text message in the currently selected WhatsApp conversation without sending; show the exact recipient and full message in the native approval card (code implemented; target-M1 test pending).
- [x] Bind approval to the exact recipient/message, expire it after five minutes, consume it once, and re-check the selected conversation and composer before sending.
- [x] Use a dedicated Send action rather than generic Accessibility clicks, Return, Space or paste; verify the exact message becomes visible and never retry an uncertain send (code implemented; target-M1 test pending).
- [x] Disambiguate every matching Contacts entry and phone option, including duplicate names, shared phone numbers and multiple numbers on one contact. Show exact contact_id, phone_index, name, organization/email domain when available, phone label and masked last four digits; wait for the user's explicit choice. WhatsApp message/attachment tools require the chosen contact_id + phone_index and resolve the current number locally; its last-four suffix is bound into the one-use approval. If the WhatsApp row cannot be matched, fail closed.
- [x] Bind the exact selected file ID, recipient and optional caption to a five-minute, one-use approval; show a local image/PDF thumbnail when supported plus filename/type/size before any clipboard or WhatsApp mutation.
- [x] After approval, fully snapshot every clipboard item/type before mutation, temporarily stage the exact file reference, restore the user's clipboard when unchanged, abort if snapshot or restoration fails, preserve user clipboard changes made during staging, verify WhatsApp's attachment preview, use one dedicated Send action and verify the filename/caption in the selected conversation. Uncertain outcomes are never retried (code implemented; target-M1 test pending).
- [x] Attempt a background-first Accessibility path for text messages without activating WhatsApp or posting global keystrokes; verify the frontmost app remains unchanged before and after Send, and fail closed if focus changes or background AX is rejected. No automatic foreground fallback (runtime proof still pending).
- [ ] Background attachment sending remains unavailable in the current desktop UI workflow; it uses foreground clipboard/keystroke staging. A separate supported integration would be needed.

### Durable task execution
- [x] Persist typed resume-safety metadata and the exact original prompt (up to 20,000 characters) in the encrypted archive for safe restart from the beginning. Step checkpoints still exclude tool arguments, recipients, file paths, document contents and stale Accessibility element IDs. Legacy records without safety metadata remain non-resumable.
- [x] Add bounded typed per-step checkpoints with deterministic SHA-256 intent digests (task ID + canonical action intent). Persist a prepared intent before any tool preparation can stage a draft, then atomically reserve it before the external action. If encrypted history cannot be saved, block the action. Executing/completed/failed/uncertain/cancelled intents cannot be replayed. This is local at-most-once protection, not downstream exactly-once delivery.
- [x] Persist up to five queued prompts (maximum 20,000 characters each) in the encrypted archive and restore them after relaunch in a waiting state. Moving a prompt into active history is atomic before execution starts. Starting them requires an explicit user action. Clearing task history also clears the queued prompts.
- [x] Keep the task runner owned by the app-lifetime mascot controller while the logged-in session is active; quitting while work is pending shows an explicit warning. Quitting still stops the active task. Encrypted queued prompts survive relaunch but require an explicit user start.
- [x] Add pause/resume/cancel controls for the active task and independent pause/resume/cancel controls for each queued task. Queued pause state persists encrypted across relaunch; interactive side-effect tasks remain sequential, while up to two isolated read-only workers can run concurrently. Pause takes effect at safe boundaries and does not interrupt an in-flight OS/provider operation.
- [x] On relaunch, show interrupted tasks and offer a user-reviewed restart from the beginning only when the task was interrupted before any tool execution or approval; never automatically replay external side effects.
- [x] Add stronger visible-evidence checks for WhatsApp sends and verify that a launched app process is returned by macOS.
- [ ] Downstream-enforced idempotency cannot be guaranteed for UI-driven WhatsApp Desktop actions because WhatsApp's UI does not accept YouAI's local idempotency UUID. Local checkpoints prevent automatic replay, but uncertain sends require manual reconciliation.
- [ ] Process-independent execution after YouAI is explicitly quit or the user logs out is not implemented. YouAI warns before quitting with pending work; queued prompts persist encrypted, while an active task is marked interrupted and is never replayed automatically.
- [x] Add up to two isolated concurrent read-only workers alongside the interactive task. Each worker has its own conversation, task ID and executor, and is limited to search_files, find_installed_applications, list_running_applications and inspect_running_app. Workers cannot read file contents or perform side effects. Approval-bearing and side-effect tasks remain serialized in the main session until per-task approval/Accessibility state is isolated.
- [ ] Broader timeout/recovery behavior and full post-action verification for every macOS integration still need work and target-M1 tests.

### File search
- [x] Search Downloads by default without opening a folder picker for ordinary Downloads requests.
- [x] Normalize filename matching so “data analyst” can match names such as `Data_Analyst_Resume.pdf`.
- [ ] Verify macOS Files and Folders permission behavior on the target M1; a denied permission must produce a clear error rather than an empty result.

### Target-Mac acceptance
- [ ] Build and test the complete macOS app with Xcode on the user's Apple Silicon M1.
- [ ] Verify mascot/menu-bar icon, Settings Close/Hide, auto-scroll, login item and window behavior.
- [ ] Live-test the configured OpenAI-compatible provider, authentication and tool-call compatibility.
- [ ] Verify voice quality and language selection.
- [ ] Verify Accessibility, Contacts, notifications and calling integrations.
- [ ] Verify WhatsApp only with a self-chat or designated test contact.

## Safety boundaries

- External actions such as sending a message, uploading a file, calling, publishing or submitting require explicit approval of the exact destination and payload.
- Never claim a send, upload, call connection or file opening succeeded without a confirming result.
- Never automatically retry an uncertain external side effect.
- The app must suppress spoken announcements and task notifications while the screen is locked or the logged-in macOS session is inactive.
- The app may continue work while other apps are active only while its process remains running in the user's active logged-in session. It does not currently survive app termination or logout.
