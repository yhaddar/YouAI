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
- Dedicated WhatsApp text-message and attachment workflows are implemented in code. Text messages are staged in the exact selected conversation, bound to a five-minute one-use approval, sent through one dedicated Send action and visually verified. Attachments are bound to exact recipient/file/caption, show a local image/PDF thumbnail when available plus filename/type/size, require approval before clipboard mutation, fully snapshot clipboard items/types, abort if clipboard contents cannot be restored or change during snapshot, recheck WhatsApp is frontmost immediately before the private paste event, restore and abort if focus changed, preserve user clipboard changes made during staging, verify WhatsApp's preview, send once and verify the filename/caption. Every matching Contacts entry and phone option is a separate user-selectable candidate, including duplicate names/shared numbers. WhatsApp message/attachment tools require the exact selected contact_id + phone_index; the current number is re-resolved locally and its last-four suffix is bound into the one-use approval. The exact visible WhatsApp row must expose that suffix; otherwise the workflow fails closed. Ambiguous UI, missing preview, changed drafts or uncertain sends fail closed; no automatic retry occurs. Target-M1 runtime verification is still required.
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
- Bounded FIFO task queue (maximum five prompts): queued prompts and each item's pause state are encrypted in the same AES-GCM task archive as task history, restored in FIFO order after relaunch, and held until the user explicitly selects Start next task. Each queued item can be paused/resumed/cancelled independently. Queue removal and clearing are persisted; no queued prompt is automatically replayed on launch.
- Encrypted task history (AES-GCM with a Keychain key restricted to the unlocked device), bounded to 100 records with restrictive file permissions; safe original prompts up to 20,000 characters are retained encrypted when restart is possible. Unfinished tasks are marked Interrupted on next launch and never replayed automatically. Tasks interrupted before any tool execution or approval can be restarted from the beginning only after a review confirmation in Settings. Legacy records without safety metadata remain non-resumable. Settings shows the latest 12 records and includes a confirmation-gated clear-history action. Read/decryption/keychain failures are surfaced in Settings, and unreadable encrypted files are not overwritten automatically.

See [docs/REQUESTED_FEATURES.md](REQUESTED_FEATURES.md) for the consolidated acceptance criteria and remaining requested work.\n\n## Automated verification

- 32 isolated Swift 6.2.1/Linux tests previously passed across action policy, state machine, file scope, endpoint transport and telephone-number normalization. The five new WhatsApp default-deny policy tests also passed in a separate isolated Swift 6.2.1/Linux package. This validates the pure policy logic only; it does not compile the full macOS app or verify Accessibility behavior on macOS. Coverage includes automatic local actions, explicit approval gates, blocked English/French/Arabic external-side-effect controls, Moroccan international/local phone formatting, and invalid phone-number rejection. This does not compile or verify the macOS Contacts/AppKit code.
- This is not a full repository build: the complete repository checkout/package and all macOS app targets have not been built in this environment.
- The Info.plist passed `plutil -lint`, and both macOS build/run shell scripts passed `bash -n` in this environment.
- GitHub Actions is configured to run Swift package build/tests, generate the Xcode project, and build/test the macOS app on a supported macOS 15 runner. The first run on the corrected runner exposed macOS Contacts API incompatibilities; these have been fixed and a clean rerun is pending.
- GitHub Actions run `50294849955` completed successfully for an earlier code state: Swift package build/tests, XcodeGen project generation, macOS app build, and macOS app scheme tests passed. It predates the latest WhatsApp identity/background, queue persistence, quit-warning and post-action verification changes; it is not verification of this branch.
- The current `feat/complete-requested-workflows` branch has intentionally not triggered GitHub Actions yet, per the user's instruction to finish implementation first. The quit warning applies only to the explicit menu-bar Quit command and does not intercept system logout/shutdown.
- No live FreeLLMAPI call or macOS runtime behavior has been verified on the user's M1 Mac.

## Not yet implemented or verified

- Live connection to the user's selected OpenAI-compatible provider, including function/tool-call compatibility against that provider.
- Image/OCR extraction, richer document formats, attachment preparation and secure file transfer.
- Accessibility inspection now targets a running app by exact bundle identifier without a manual app-picker dialog. Robust multi-step automation, reliable window targeting, waits and recovery are still incomplete; keyboard shortcuts may foreground the target app.
- macOS build/runtime verification of the Accessibility integration and TCC permission flow.
- Just-in-time permission request flows and runtime verification of each macOS permission on the target Mac.
- Targeted Apple Events/Automation integrations.
- Browser page interaction beyond opening a URL.
- Dedicated WhatsApp text-message and attachment workflows are implemented in code as described above. They still require target-M1 runtime verification and fail closed on ambiguous Accessibility controls. Generic Send/Attach/Upload/Paste controls remain blocked; only the dedicated approved workflows can invoke their specialized actions.
- Contacts lookup and outgoing call handoff are implemented in code, but still require a successful macOS build and runtime verification with the Contacts permission prompt and FaceTime/iPhone Continuity or another configured calling app. The approval shows the exact contact and full number; YouAI can verify only that macOS accepted the `tel:` URL handoff, not that the call connected.
- WhatsApp text messages now attempt a background-first Accessibility path without activating the WhatsApp window or posting global keystrokes. Staging and sending also check that the frontmost app remains unchanged; if focus changes, the action aborts or reports an uncertain outcome and never retries. If draft staging cannot be verified, no Send action is attempted and the user must inspect the draft; if the dedicated AX Send action is rejected, the send outcome is reported as uncertain and the conversation/draft must be inspected before any retry. This is best-effort only; target-M1 verification is required. Attachment upload still requires foreground clipboard/keystroke interaction. WhatsApp Cloud API is not a drop-in replacement for a personal desktop account and requires a Business Platform setup, recipient opt-in and applicable template rules; do not silently switch the user's personal account to it.
- Streaming responses, robust retries and timeout recovery.
- Verify speech output voice availability and quality on the M1 Mac; validate Moroccan Darija transcription quality.
- Full permission-request lifecycle and runtime validation.
- Post-action verification, richer action audit details and task recovery; deterministic SHA-256 task/action digests are stored in the encrypted checkpoint journal and durably reserved before preparation/execution, blocking repeated or uncertain side effects. This is local at-most-once behavior, not an exactly-once guarantee from WhatsApp.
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
- The existing ChatViewModel remains retained by MascotPanelController, so current in-memory tasks can continue while the panel is collapsed or another app is active.
- Task history/inbox and a bounded temporary queue are implemented separately. Encrypted history stores privacy-minimal per-step checkpoints with a schema version, stable local correlation UUID and lifecycle phase; no tool payloads are persisted. In-flight steps become uncertain after relaunch and are never replayed. Task notifications include an “Open Result” action bound to the task ID; when a typed URL/file result exists, the action opens that URL or reveals that exact authorized file in Finder. Otherwise it opens the matching chat response. Guaranteed lock-screen suppression remains best-effort and depends on macOS lock events.
- macOS notification authorization, notification-click handling, lock/unlock observation and speech behavior require successful CI plus target-M1 runtime verification. The click handler calls the completion handler and then activates the app on the main actor. See docs/PROACTIVE_ASSISTANT.md and docs/M1_ACCEPTANCE_TEST.md.


## Concurrent read-only workers

- Up to two isolated workers can run concurrently with the interactive session. Each worker has a separate conversation, task ID and LocalToolExecutor; worker conversations are not persisted as the main chat.
- Worker tool access is restricted to file/app search and read-only app inspection. File-content reads, Contacts, WhatsApp, calls, opening apps/files/URLs and all mutations are blocked before preparation/execution.
- Interactive approval-bearing and side-effect tasks remain serialized. Full concurrent side-effect execution is deferred until per-task approval and Accessibility state can be isolated and verified.
