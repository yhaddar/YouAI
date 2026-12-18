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
- [x] Bounded FIFO queue (five waiting prompts) and encrypted task-history inbox.
- [x] Persist conservative resume-safety metadata; after relaunch, offer a review-confirmed restart only for interrupted tasks that never entered tool execution or approval.
- [x] Contact lookup and an exact-contact/exact-number approval before the macOS calling-app handoff.
- [x] Downloads is the default filename-search scope; matching normalizes spaces, punctuation and underscores, and access failures are reported instead of silently returning zero results.

## Still required

### Proactive task completion
- [x] Add a task-specific “Open Result” notification action that opens the assistant and scrolls to the matching task response in chat.
- [ ] Add a separate typed result action for verified local files or URLs, show the exact target, and open/reveal only that exact target when selected. The notification action currently opens the matching assistant response, not an external file.
- [x] Keep notification previews generic; speak the detailed summary only in the active unlocked session (runtime lock/session behavior still requires target-M1 verification).
- [ ] Verify completion notifications and speech on the target M1 Mac, including lock, unlock, fast user switching and permission-denied cases.

### WhatsApp message and attachment workflow
- [ ] Resolve the requested contact and exact WhatsApp conversation; ask the user to disambiguate duplicate names.
- [ ] Stage the exact message without sending and show the recipient plus complete message for review.
- [ ] Require one final explicit approval tied to the exact recipient and exact message payload.
- [ ] Use a dedicated send operation; never use a generic Send click, Return, Space or paste as a bypass.
- [ ] Verify the sent message appears in the intended conversation; do not retry an uncertain send.
- [ ] For attachments, bind the exact selected file, recipient and optional caption; show the attachment preview and request final approval before upload.
- [ ] Verify the resulting attachment/message in the intended conversation.
- [ ] Investigate a supported background-capable integration. Do not claim WhatsApp Desktop Accessibility works in the background unless it is proven on the target Mac; UI automation may require foreground activation.

### Durable task execution
- [x] Persist typed resume-safety metadata without secrets, document contents or stale Accessibility element IDs. Legacy records without this metadata are not resumable.
- [ ] Add richer versioned per-step checkpoints and idempotency keys.
- [ ] Keep task execution owned by an app-lifetime coordinator while the logged-in session is active.
- [ ] Add pause, resume and cancel controls for independent tasks.
- [x] On relaunch, show interrupted tasks and offer a user-reviewed restart from the beginning only when the task was interrupted before any tool execution or approval; never automatically replay external side effects.
- [ ] Add idempotency keys, post-action verification, timeout handling and structured recovery.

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
