# YouAI implementation status

## Implemented in the current native-app foundation

- SwiftUI/AppKit floating-panel app target, generated with XcodeGen.
- Menu-bar item with Open YouAI Chat, Show Mascot and Quit controls.
- Mascot states for greeting, thinking, working, approval, success, idle and error.
- Animated expressive mascot avatar with state-dependent glow/pulse in a compact borderless floating launcher; a separate chat window opens on click and can close without hiding the mascot. Both windows are draggable and save their positions.
- Text chat with in-memory conversation context and optional AES-GCM encrypted local persistence. Assistant greeting and responses are English-only, as requested. Spoken output remains separately configurable for automatic, Darija, French or English.
- OpenAI-compatible Chat Completions client with configurable endpoint/model and Bearer API-key authentication; FreeLLMAPI Desktop is the default local endpoint. Keys are stored in Keychain; bounded retries cover transient network failures and HTTP 429/5xx responses.
- API key storage in macOS Keychain; endpoint/model preferences in UserDefaults.
- Settings includes a live provider connection-test action.
- Basic function/tool-call request and response parsing.
- Active-task controls support cooperative pause/resume/cancel. Pause takes effect at safe boundaries and does not interrupt a provider or OS operation already in progress; cancellation warns that an action already in progress may have completed.
- Local actions: list running applications, discover installed applications by name, launch an installed application without intentionally activating its window, request graceful app quit (never force-quit), and open an HTTP/HTTPS URL.
- Contacts lookup using the macOS Contacts permission flow; name filtering uses the supported Contacts predicate, while phone-number searches enumerate and compare digits locally because macOS does not expose the iOS phone-number predicate or limited-authorization status. Only matching names, phone labels and masked last-four-digit suffixes are sent to the configured AI provider; full phone numbers remain local.
- Outgoing call handoff through the macOS `tel:` handler after one final approval showing the exact contact and full phone number. YouAI reports only that macOS accepted the handoff, not that the call connected.
- Accessibility inspection of a specifically identified running app by bundle identifier, returning control roles/labels without a manual app picker or reading text-field contents.
- Routine non-Send control clicks, exact-text entry and allowlisted keyboard shortcuts (`Tab`, `Escape`, `Command+A`, `Command+V`) run automatically during a user-requested task. Destructive controls require approval. Generic clicks on controls that send, share, publish, forward, attach, upload, call, pay, purchase, book, reserve, confirm, subscribe or submit, and Return/Space shortcuts, remain blocked unless a dedicated action workflow provides final confirmation.
- Explicitly requested copying of a selected local file reference to the macOS clipboard, with the exact filename shown in the approval. This separate clipboard tool is not used by the dedicated WhatsApp attachment workflow.
- WhatsApp generic Accessibility clicks use default-deny in inspected WhatsApp Desktop/Web contexts: conversation rows/cells and an explicit navigation-button allowlist are allowed; unknown/icon-only buttons, menu items and file-picker controls are blocked. Generic Command+V and Paste remain blocked.
- Dedicated WhatsApp text-message and attachment workflows are implemented in code. Text messages are staged in the exact selected conversation, bound to a five-minute one-use approval, sent through one dedicated Send action and visually verified. Attachments are bound to exact recipient/file/caption, show a local image/PDF thumbnail when available plus filename/type/size, require approval before clipboard mutation, fully snapshot clipboard items/types, abort if clipboard contents cannot be restored or change during snapshot, recheck WhatsApp is frontmost immediately before the private paste event, restore and abort if focus changed, preserve user clipboard changes made during staging, verify WhatsApp's preview, send once and verify the filename/caption. Duplicate visible display names can be disambiguated with a Contacts-derived last-four-digit suffix only when that suffix is exposed by the same selected WhatsApp row; otherwise the workflow fails closed. Ambiguous UI, missing preview, changed drafts or uncertain sends fail closed; no automatic retry occurs. Target-M1 runtime verification is still required.
- Accessibility control metadata is sent to FreeLLMAPI; text-field contents are not read during inspection.
- Downloads is the default filename-search scope, so ordinary Downloads searches do not trigger a folder picker. A custom folder can still be explicitly selected; search is limited to that one scope, and opening results remains scoped.
- Approved extraction from UTF-8 text files (128 KB maximum) and PDFs (20 MB maximum, text extraction only); extracted content is sent to FreeLLMAPI only after explicit confirmation.
- Read-only file search executes only inside Downloads by default or a custom folder explicitly selected by the user; opening a requested file from that scoped folder is a routine local action.
- Filename search sends matching filenames and opaque IDs to FreeLLMAPI; absolute paths stay local. File contents are sent only through the separately approved read-file action.
- Choosing a replacement folder revokes the previous in-memory folder scope before the new selection dialog opens.
- Core risk policy, explicit task state machine and file-scope path validation (including symlink escape rejection).
- Push-to-talk speech capture; recording begins only after the microphone button is pressed, with separate starting/recording/processing states to prevent overlapping capture requests. Closing the chat cancels startup/recording and stops speech output.
- Speech recognition explicitly requires on-device support; microphone audio is not sent to Apple or a remote speech service. Unsupported locales are blocked with a user-visible message.
- Optional spoken assistant responses and selectable Auto/Arabic/French/English speech recognition/output language using installed macOS voices.
- Visible recording/recognition status and microphone/speech permission descriptions.
- Permission dashboard showing Accessibility, Microphone, Speech Recognition and Automation status with direct System Settings shortcuts.
- Local JSONL action audit with restrictive directory/file permissions; records timestamp, tool name and outcome only, excluding message text, recipients, file contents, clipboard data and absolute paths. Settings provides a Finder shortcut.
- Optional encrypted conversation persistence (off by default): AES-GCM encrypted snapshot, 256-bit key in macOS Keychain, restrictive local file permissions, restore on launch, and a confirmation-gated clear-history action.
- Optional launch-at-login registration through `SMAppService`.
- Bounded FIFO task queue (maximum five prompts): queued prompts and each item's pause state are encrypted in the same AES-GCM task archive as task history, restored in FIFO order after relaunch, and held until the user explicitly selects Start next task. Each queued item can be paused/resumed/cancelled independently. Queue removal and clearing are persisted; no queued prompt is automatically replayed on launch. If encrypted storage cannot save a queue change, YouAI warns that the state is memory-only and refuses to start a queued task until the atomic queue-to-history transition can be persisted.
- Encrypted task history (AES-GCM with a Keychain key restricted to the unlocked device), bounded to 100 records with restrictive file permissions; safe original prompts up to 20,000 characters are retained encrypted when restart is possible. Unfinished tasks are marked Interrupted on next launch and never replayed automatically. Tasks interrupted before any tool execution or approval can be restarted from the beginning only after a review confirmation in Settings. Legacy records without safety metadata remain non-resumable. Settings shows the latest 12 records and includes a confirmation-gated clear-history action. Read/decryption/keychain failures are surfaced in Settings, and unreadable encrypted files are not overwritten automatically.

See [docs/REQUESTED_FEATURES.md](REQUESTED_FEATURES.md) for the consolidated acceptance criteria and remaining requested work.\n\n## Automated verification

- 32 isolated Swift 6.2.1/Linux tests previously passed across action policy, state machine, file scope, endpoint transport and telephone-number normalization. The five new WhatsApp default-deny policy tests also passed in a separate isolated Swift 6.2.1/Linux package. This validates the pure policy logic only; it does not compile the full macOS app or verify Accessibility behavior on macOS. Coverage includes automatic local actions, explicit approval gates, blocked English/French/Arabic external-side-effect controls, Moroccan international/local phone formatting, and invalid phone-number rejection. This does not compile or verify the macOS Contacts/AppKit code.
- This is not a full repository build: the complete repository checkout/package and all macOS app targets have not been built in this environment.
- The Info.plist passed `plutil -lint`, and both macOS build/run shell scripts passed `bash -n` in this environment.
- GitHub Actions run `50306437277` passed on the `macos-26` runner for the consolidated PR head: Swift package build, Swift package tests, XcodeGen project generation, macOS app build and macOS app scheme tests all succeeded.
- This is a full CI build/test of the repository, not a live runtime test on the user's MacBook M1. No live FreeLLMAPI call, WhatsApp Desktop interaction, Accessibility permission flow, notification/lock behavior or speech quality has been verified on the target Mac.
- Earlier successful CI run `50294849955` covered an older code state and is superseded by `50306437277`.

## Not yet implemented or verified

- Live connection to the user's selected OpenAI-compatible provider, including function/tool-call compatibility against that provider.
- General image/OCR extraction and richer document formats beyond the currently supported text/PDF extraction and WhatsApp image/PDF preview.
- Accessibility inspection now targets a running app by exact bundle identifier without a manual app-picker dialog. Robust multi-step browser/page automation, reliable window targeting, waits and recovery are still incomplete; keyboard shortcuts may foreground the target app.
- macOS build/runtime verification of the Accessibility integration and TCC permission flow.
- Just-in-time permission request flows and runtime verification of each macOS permission on the target Mac.
- Targeted Apple Events/Automation integrations.
- Browser page interaction beyond opening a URL.
- Dedicated WhatsApp text-message and attachment workflows are implemented in code as described above. They still require target-M1 runtime verification and fail closed on ambiguous Accessibility controls. Generic Send/Attach/Upload/Paste controls remain blocked; only the dedicated approved workflows can invoke their specialized actions.
- Contacts lookup and outgoing call handoff are implemented in code, but still require a successful macOS build and runtime verification with the Contacts permission prompt and FaceTime/iPhone Continuity or another configured calling app. The approval shows the exact contact and full number; YouAI can verify only that macOS accepted the `tel:` URL handoff, not that the call connected.
- WhatsApp text messages now attempt a background-first Accessibility path without activating the WhatsApp window or posting global keystrokes. If draft staging cannot be verified, no Send action is attempted and the user must inspect the draft; if the dedicated AX Send action is rejected, the send outcome is reported as uncertain and the conversation/draft must be inspected before any retry. This is best-effort only; target-M1 verification is required. Attachment upload still requires foreground clipboard/keystroke interaction. WhatsApp Cloud API is not a drop-in replacement for a personal desktop account and requires a Business Platform setup, recipient opt-in and applicable template rules; do not silently switch the user's personal account to it.
- Streaming responses and broader timeout/recovery behavior for every macOS integration.
- Verify speech output voice availability and quality on the M1 Mac; validate Moroccan Darija transcription quality.
- Full permission-request lifecycle and runtime validation.
- Background WhatsApp attachment sending; the current desktop workflow still requires foreground clipboard/keystroke staging.
- Downstream exactly-once idempotency for WhatsApp Desktop UI actions; local checkpoints/correlation IDs prevent automatic replay but cannot guarantee delivery exactly once.
- Independent concurrent task execution; tasks remain sequential to avoid shared conversation, approval and Accessibility races.
- Process-independent continuation after explicit app Quit or user logout; queued prompts persist, but an active task stops and is marked interrupted.
- Full post-action verification for every macOS integration; WhatsApp send and app-launch checks are stronger, but other actions still need broader verification.
- Reproducible local unsigned Release build and launch scripts are available; code signing, notarization, DMG packaging and installer remain.
- Full acceptance test on the user's M1 Mac.

## Local verification on the target Mac

```sh
brew install xcodegen
xcodegen generate
swift test
xcodebuild -project YouAI.xcodeproj -scheme YouAI -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project YouAI.xcodeproj -scheme YouAI -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

Do not mark macOS runtime behavior verified until it has been tested on the target Apple Silicon Mac.


## Proactive task completion announcements

- Added a process-level announcer for final assistant success and failure responses.
- Added macOS UserNotifications delivery and spoken summaries through the existing speech synthesis manager.
- Added independent Settings toggles for task notifications and spoken task-completion announcements.
- Added best-effort suppression while the macOS screen is locked or the logged-in session becomes inactive.
- Added pure policy tests covering success, failure, disabled channels, locked/inactive-session suppression and generic notification text that avoids exposing task details.
- The existing ChatViewModel remains retained by MascotPanelController, so tasks continue while the panel is collapsed or another app is active in the logged-in session. The explicit menu-bar Quit command warns when tasks or queued prompts remain; system logout/shutdown is not blocked.
- Task history and a bounded encrypted queue are persisted in the AES-GCM archive. Up to five queued prompts (20,000 characters each) retain independent pause state and can be paused/resumed/cancelled; execution is sequential. Moving a queued prompt into active task history is atomic and fails closed if encrypted storage cannot save the transition. Safe restart retains the exact original prompt (up to 20,000 characters) only when interrupted before any tool execution or approval; in-flight steps become uncertain and are never replayed.
- Task notifications include an “Open Result” action bound to the task ID; when a typed URL/file result exists, the action opens that URL or reveals that exact authorized file in Finder. Opaque result actions fall back to the matching chat after app restart. Guaranteed lock-screen suppression remains best-effort and depends on macOS lock events.
- macOS notification authorization, notification-click handling, lock/unlock observation and speech behavior require successful CI plus target-M1 runtime verification. The click handler calls the completion handler and then activates the app on the main actor. See docs/PROACTIVE_ASSISTANT.md and docs/M1_ACCEPTANCE_TEST.md.


## Contact selection, concurrent read-only work and side-effect safety

- WhatsApp message and attachment preparation now require the exact Contacts `contact_id` + `phone_index` selected by the user. Duplicate names, shared phone numbers and multiple phone options remain separate candidates. The full normalized phone number is fingerprinted locally and rechecked after re-resolving the contact; only the masked last four digits are exposed to the model and bound into the one-use approval.
- WhatsApp text staging/sending uses background Accessibility without activating WhatsApp and checks that the frontmost app remains unchanged. If focus changes or background AX is rejected, the operation stops or reports uncertainty and never retries. Target-M1 proof is still required. Attachment staging remains foreground-based.
- Encrypted task checkpoints now store a deterministic SHA-256 task/action intent digest, not raw tool arguments. The intent is saved before preparation can stage a draft, then reserved before the external action. Storage failure blocks execution; interrupted prepared side effects become uncertain/manual-reconciliation and cannot be safely restarted. This is local at-most-once protection, not exactly-once delivery by WhatsApp.
- Up to two isolated read-only workers can run concurrently alongside the interactive session. They have independent conversations, task IDs and executors and are limited to `search_files`, `find_installed_applications`, `list_running_applications` and `inspect_running_app`. Workers cannot read file contents or perform side effects and are not resumable. Approval-bearing and side-effect tasks remain serialized in the interactive session.
- `scripts/verify-m1.sh` is the target-M1 build/test entry point. It checks arm64, runs Swift package tests, generates the Xcode project, builds the Release app, runs the macOS app scheme tests and verifies the app binary architecture. Runtime permission, WhatsApp, voice and lock/unlock checks remain manual in `docs/M1_ACCEPTANCE_TEST.md`.
