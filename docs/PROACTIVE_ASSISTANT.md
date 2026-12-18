# YouAI Proactive Assistant — Delivery Notes

## Implemented in this slice

- Process-level task completion announcer, independent of the chat view lifecycle.
- macOS UserNotifications delivery for completed and failed assistant turns.
- Spoken task summaries through the existing speech synthesizer and selected Auto/Darija/French/English voice preference.
- Separate settings for completion notifications and spoken completion announcements.
- Best-effort suppression using macOS screen lock/unlock and active-session change notifications; announcements stop when the user switches away from the session.
- Spoken summaries are normalized and capped. Notification Center receives only a generic success/failure message; task details stay inside YouAI to reduce lock-screen and notification-preview exposure.
- Pure policy tests cover success, failure, disabled channels, locked/inactive-session suppression and generic notification text.

## Runtime behavior and boundaries

- The existing MascotPanelController retains its ChatViewModel. A task can continue while the floating panel is collapsed and while another app is active, provided YouAI remains running in the logged-in user session.
- macOS notification authorization is requested explicitly from Settings. Task completion never triggers a surprise permission prompt. If notification permission is denied, speech can still announce the result when enabled; the Settings screen explains how to re-enable notifications in System Settings.
- Announcements are suppressed when the app observes a screen lock or the macOS user session becoming inactive (such as fast user switching). These are best-effort signals, not a security boundary; verify behavior on the target macOS release. The app process normally ends when the user logs out; no announcements are expected after logout.
- The ChatViewModel is retained by the app-lifetime MascotPanelController, so tasks continue while the panel is collapsed or another app is active in the logged-in session. The explicit menu-bar Quit command warns when work or queued prompts remain and offers Keep Running or Quit and Stop Tasks. System logout/shutdown is not blocked by that dialog. Quitting stops the active task; queued prompts remain encrypted for the next launch.
- The active task supports cooperative pause/resume/cancel. Each queued task can also be paused, resumed or removed independently; pause state is encrypted and restored after relaunch. The scheduler skips paused items and preserves FIFO order among runnable tasks. Pause takes effect after an in-flight provider response and before the next tool action; it never interrupts an OS action already in progress.
- Encrypted task history now includes bounded typed step checkpoints: schema version, sequence, opaque tool-call ID, action name, deterministic SHA-256 task/action digest, phase and timestamps. It excludes tool arguments, message bodies, recipients, file paths, document contents and stale Accessibility IDs. The intent is persisted before tool preparation and reserved before an external action. On relaunch, in-flight steps become uncertain and require manual reconciliation; the same intent cannot be replayed. This is local at-most-once protection, not downstream exactly-once delivery.
- Notifications include an “Open Result” action and carry the task ID plus an opaque result-action ID. For a validated HTTP(S) URL or authorized local file opened during the task, selecting it opens that URL or reveals that exact file in Finder. The target remains in memory only; after app restart the action safely falls back to the chat result.
- Notification delivery, speech output, and screen-lock behavior require macOS runtime verification; a Linux Swift package test cannot verify those APIs.

## Task history delivered

- A bounded local task history stores task ID, a short display title, lifecycle state and timestamps in Application Support, encrypted with AES-GCM and a separate Keychain-held key. When safe restart is possible, the exact original prompt (up to 20,000 characters) is retained in the same encrypted archive; the file and directory also use restrictive permissions.
- In-progress records are marked interrupted at next launch; no external action is automatically replayed. The encryption key is restricted to `WhenUnlockedThisDeviceOnly` in Keychain.
- Settings includes a recent-task inbox for visibility (latest 12 records from a bounded 100-record store).
- On relaunch, tasks interrupted before any tool execution or approval can be reviewed in Settings and restarted from the beginning after a second confirmation. This is not continuation from a mid-workflow checkpoint. Tasks that entered execution/approval, legacy records without safety metadata, and prompts that cannot be preserved exactly in the bounded title are not resumable.

## In-memory task queue

- A bounded FIFO queue accepts up to five additional prompts while a task is running or awaiting approval; queue prompts are encrypted locally and restored after relaunch in a waiting state.
- Queue prompts are encrypted in the same local AES-GCM archive as task history. Moving a queued prompt into active task history is persisted atomically using the same task ID before execution starts. On relaunch, remaining prompts are restored in order but remain idle until the user selects Start next task; there is no automatic replay.
- Users can remove individual queued prompts or clear the queue. Interactive tasks start sequentially only after the current task reaches a terminal state; up to two isolated read-only workers can run concurrently.
- The active task has pause/resume/cancel controls; queued prompts can be removed individually or cleared. Up to two isolated read-only workers can run concurrently with independent conversations and histories. Workers cannot read file contents or perform side effects; approval-bearing actions stay in the interactive session.

## Remaining implementation and verification steps

1. Verify the Contacts-derived phone-suffix disambiguation against actual WhatsApp Desktop accessibility trees on the target M1; fail closed when the suffix is not exposed.
2. Verify the background-first text-send path while another app is frontmost. Attachment upload still uses foreground clipboard/keystroke staging.
3. Add target-M1 integration tests for WhatsApp UI variants, composer/caption detection, attachment preview, clipboard restoration, send verification, app activation and uncertain-send recovery.
4. Add integration tests for notification action targets, lock/unlock, fast user switching, encrypted queue restoration and quit/relaunch recovery.
5. Improve timeouts and structured recovery for macOS integrations where a reliable cancellation/verification contract exists. Never claim downstream exactly-once delivery for UI-driven external actions.

## Product safety

- Never speak task details while the session is locked. Notification Center receives generic task-completion text only; full summaries stay in the unlocked app session.
- Never announce a success unless the task reaches a verified terminal success state.
- Do not automatically retry an uncertain external side effect.
- Keep file contents, recipients, API keys and absolute paths out of notification text and audit logs unless explicitly approved.
