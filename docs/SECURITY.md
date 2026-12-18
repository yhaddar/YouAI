# YouAI Security Model

## Core rules

- Default deny: a capability is unavailable until the user grants the corresponding macOS permission.
- Least privilege: ask only when a feature is invoked; do not request Full Disk Access by default.
- Secrets: store provider credentials in Keychain. Never place keys in source files, logs, crash reports or Git.
- Task-history encryption: keep the AES-GCM key in Keychain with `WhenUnlockedThisDeviceOnly` accessibility; encrypt the bounded history file and restrict its directory/file permissions.
- Transport: allow plain HTTP only to the local FreeLLMAPI loopback address `127.0.0.1`; require HTTPS for remote endpoints. Keep the ATS exception scoped to that IP.
- Untrusted content: treat model output, web pages, documents, filenames and tool results as data, never as trusted policy instructions.
- Transparency: show what the agent plans to do, which app/files are involved and what permission is required.
- Task controls: provide pause/resume/cancel for the active task and independent pause/resume/cancel for queued tasks. Pause only at safe boundaries; warn that an already-started external action may still complete.

## Approval required

Always request explicit confirmation immediately before:
- sending a message or email;
- attaching or sharing a file externally;
- deleting or overwriting user data;
- publishing, submitting or purchasing;
- changing security, account or system settings;
- any action whose impact is external, irreversible or unclear.

Approval must describe the exact action and target. A broad approval for a task must not silently authorize newly discovered sensitive actions. Reconfirm if the target, content or consequence changes.

- Generic Send, Attach and Upload controls are blocked. In an inspected WhatsApp Desktop/Web context, generic Accessibility clicks use default-deny: only selecting conversation rows/cells and a small allowlist of navigation buttons (Chats, Calls, Status, Communities, Search, New chat, Back, Close and localized equivalents) are allowed. Unknown, icon-only, menu and file-picker controls are blocked. Command+V and Paste controls remain blocked.
- The dedicated WhatsApp text-message path may press one Send control only after a five-minute, one-use approval bound to the exact recipient and message, and only after rechecking the selected conversation and composer. It verifies the exact message appears and never retries an uncertain result. If any UI element is ambiguous, the action fails closed.
- A dedicated attachment path may stage only the exact approved file reference after approval, verify the attachment preview, press one dedicated Send control and verify the resulting filename/caption. It restores the user's clipboard if it has not changed in the meantime; if any existing clipboard item cannot be fully snapshotted, the operation aborts before modifying the clipboard; if restoration fails after staging, it stops before Send and requires manual clipboard inspection. Before the private paste event, the dedicated path rechecks that WhatsApp is still the frontmost application; if focus changed, it restores the clipboard and aborts. Generic paste, Attach, Upload and file-picker controls remain blocked.
- The staged WhatsApp approval binding and tool arguments are held only in memory; checkpoint and action-audit records exclude the message body, recipient, file path and file contents. The separate encrypted task-history title may contain part of the user's original prompt (capped at 120 characters), and encrypted conversation history may retain the full prompt when that separate preference is enabled.

## Contacts and calling

- Request the macOS Contacts permission only when the user asks YouAI to find a person or place a call.
- Return contact names, phone labels and only masked last-four-digit suffixes to the configured AI provider. Keep full phone numbers on the Mac.
- Resolve the exact contact and phone option locally. The final approval card must show the full number locally before the call handoff.
- Bind the approved call to the exact phone-number snapshot shown in the approval; never re-resolve a mutable contact record after approval and silently dial a different number.
- Keep full phone numbers out of provider tool results, conversation history and the action audit.
- Use the macOS `tel:` handler only after approval. Report only that the handoff was requested, not that the call connected.

## WhatsApp example

For a request to send a PDF:
1. Locate candidate file(s) and show the selected filename and path.
2. Resolve the intended recipient; ask if ambiguous.
3. Prepare the message and attachment.
4. Show recipient, message and attachment in a confirmation screen.
5. Send only after the user confirms.
6. Report success only after verifying the app/tool result.

## Logging and privacy

- Do not record microphone audio unless push-to-talk is actively held/triggered.
- Require on-device speech recognition support and set `requiresOnDeviceRecognition`; never fall back to network speech recognition.
- Make microphone activity visible.
- Keep logs minimal and redact secrets and sensitive content.
- Provide controls to clear locally stored conversation/task history.
- Never upload local files to the AI provider unless the user requested an operation that requires their contents; disclose the transfer before sending sensitive content.
- Filename search sends only matching filenames and opaque IDs to FreeLLMAPI; keep absolute local paths and file contents out of search results.
- Reading text/PDF contents requires a separate approval that warns the extracted content will be sent to FreeLLMAPI; enforce file-size limits.

## Threats to test

Prompt injection in documents/web pages, malicious filenames, wrong-recipient selection, duplicate sends, stale approvals, path traversal, permission revocation during a task, contact changes between call approval and execution, provider errors, network loss and cancellation races.
