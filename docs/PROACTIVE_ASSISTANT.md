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
- Task execution itself is still in-memory. Quitting YouAI or terminating the process stops it; the history persists only the original short prompt, lifecycle state and a conservative resume-safety flag, not provider/tool execution checkpoints.
- Notifications include an “Open Result” action and carry the task ID. Selecting it activates the assistant and scrolls to the matching task's final response in chat. This does not yet open an external file or URL result.
- Notification delivery, speech output, and screen-lock behavior require macOS runtime verification; a Linux Swift package test cannot verify those APIs.

## Task history delivered

- A bounded local task history stores task ID, a short task title, lifecycle state and timestamps in Application Support, encrypted with AES-GCM and a separate Keychain-held key; the file and directory also use restrictive permissions.
- In-progress records are marked interrupted at next launch; no external action is automatically replayed. The encryption key is restricted to `WhenUnlockedThisDeviceOnly` in Keychain.
- Settings includes a recent-task inbox for visibility (latest 12 records from a bounded 100-record store).
- On relaunch, tasks interrupted before any tool execution or approval can be reviewed in Settings and restarted from the beginning after a second confirmation. This is not continuation from a mid-workflow checkpoint. Tasks that entered execution/approval, legacy records without safety metadata, and prompts that cannot be preserved exactly in the bounded title are not resumable.

## In-memory task queue

- A bounded FIFO queue accepts up to five additional prompts while a task is running or awaiting approval.
- Users can remove individual queued prompts or clear the queue. Tasks start sequentially only after the current task reaches a terminal state.
- Queue contents are intentionally not persisted; quitting YouAI discards them. They are not automatically replayed after relaunch.
- This queue does not yet provide pause/resume, durable execution checkpoints or independent concurrent task execution.

## Next implementation steps

1. Add richer typed, versioned per-step checkpoints that exclude secrets, file contents and stale Accessibility element IDs.
2. Move execution ownership fully into an app-lifetime task coordinator, with cancellation tokens and bounded concurrency.
3. Extend reviewed resume from safe-start-only to safe per-step checkpoints; never replay a previous tool call or external side effect automatically.
4. Add typed result actions (open file, reveal in Finder, open URL) with exact target binding and validation; the current notification action opens the matching chat response.
5. Add idempotency keys and post-action verification to prevent duplicate external side effects.
6. Add integration tests for app deactivation, panel collapse, notification authorization denied/granted, lock/unlock and relaunch recovery.
7. Add resource budgets and back-pressure for concurrent tasks and model/tool calls.

## Product safety

- Never speak task details while the session is locked. Notification Center receives generic task-completion text only; full summaries stay in the unlocked app session.
- Never announce a success unless the task reaches a verified terminal success state.
- Do not automatically retry an uncertain external side effect.
- Keep file contents, recipients, API keys and absolute paths out of notification text and audit logs unless explicitly approved.
