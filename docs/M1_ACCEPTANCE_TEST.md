# YouAI — M1 acceptance checklist

Run this only on the target Apple Silicon Mac. Do not mark any macOS-only capability verified from Linux syntax checks or source inspection.

## 1. Build and launch

- [ ] Install Xcode 16+ and XcodeGen (brew install xcodegen).
- [ ] From the repository root run: bash scripts/verify-m1.sh. It verifies arm64, runs the Swift package tests, generates the Xcode project, builds/signs the Release app, runs the macOS app scheme tests and checks the resulting app binary architecture.
- [ ] Confirm dist/YouAI.app exists and opens.
- [ ] If Gatekeeper blocks the unsigned local build, use Finder → right-click YouAI.app → Open, then confirm.
- [ ] Confirm the YouAI menu-bar item appears.
- [ ] Confirm the compact mascot with the supplied AssistantIcon appears on top of normal windows and in another Space.
- [ ] Drag the mascot to a new position, quit and relaunch; confirm its position is restored.
- [ ] Click the mascot to open chat; close chat and confirm the mascot remains visible.
- [ ] Use the menu-bar items to reopen chat and show the mascot.

## 2. Provider API

- [ ] Start the configured OpenAI-compatible provider (FreeLLMAPI Desktop is the default local option).
- [ ] In Assistant Settings confirm the endpoint/model and enter the provider API key.
- [ ] Save the key to Keychain and test the connection.
- [ ] Confirm an invalid key and a stopped provider show clear errors.
- [ ] Confirm remote HTTP endpoints are rejected and remote HTTPS endpoints are accepted by transport policy.

- [ ] Confirm the greeting and all assistant text replies remain in English even when the user types in another language.

## 3. Permissions and voice

- [ ] Open the Permissions section and check Accessibility, Contacts, Microphone and Speech Recognition status.
- [ ] Press Push to Talk and confirm macOS requests microphone and Speech Recognition permissions only at that point.
- [ ] Confirm recording is visibly indicated and stops when Push to Talk is pressed again.
- [ ] Close the chat while recording and confirm microphone capture stops immediately.
- [ ] Confirm unsupported on-device locales are blocked without sending microphone audio to Apple.
- [ ] Test Arabic (including ar-MA fallback), French and English recognition on-device.
- [ ] Enable spoken replies and verify voice/language selection; disable it and confirm speech stops.

## 4. Local agent safety

- [ ] Ask YouAI to find an installed app; verify only names and bundle identifiers are returned.
- [ ] Ask it to launch a harmless test app; verify it launches automatically without a separate approval and does not intentionally activate its window.
- [ ] Ask it to list running apps and quit a harmless test app; verify graceful quit requires approval and is not force-quit.
- [ ] Ask to search Downloads for a known filename without choosing a folder; verify the search runs directly and paths/file contents are not returned.
- [ ] Search for “data analyst” when a test file is named `Data_Analyst_Resume.pdf`; verify punctuation/space normalization finds it.
- [ ] Deny Downloads access in macOS Privacy & Security and verify YouAI reports a clear permission error instead of “no results”.
- [ ] Explicitly select a different temporary folder and verify subsequent searches stay within that selected folder.
- [ ] Ask to open a selected file from the authorized folder; verify it opens automatically.
- [ ] Ask to read a small text/PDF file; verify the approval warns that extracted text is sent to FreeLLMAPI.
- [ ] Inspect a test app by bundle identifier; verify no manual app picker or conversational approval appears, and only visible labels/roles are shared after Accessibility permission is granted.
- [ ] Click and enter draft text in a harmless test app; verify routine steps run automatically and a fresh inspection is required after each mutation. Verify destructive controls still require approval.
- [ ] Trigger the same side-effect action twice in one task; verify the duplicate is blocked.
- [ ] Start a multi-step task and press Stop; verify no later tools run and the UI warns about an action already in progress.
- [ ] Attempt to quit from the menu bar while a task is active; verify YouAI warns that the task will stop and offers Keep Running vs Quit and Stop Tasks. Choose Keep Running and verify the task continues with the panel hidden; separately choose Quit and verify the task is marked interrupted after relaunch and never replayed automatically.
- [ ] Trigger macOS logout/shutdown while work is pending; verify the user-initiated Quit warning does not block system logout/shutdown and the active task is marked interrupted on the next login.

## 5. Contacts and calling

- [ ] Ask YouAI to search for a designated test contact; verify macOS shows the Contacts permission prompt on first use.
- [ ] Verify tool output contains the contact name, phone label and only the last four digits, not the full number.
- [ ] After a call handoff, verify the full number appears only in the local approval card, not in provider tool results, chat history or the audit log.
- [ ] If multiple contacts or numbers match, verify YouAI asks which exact one is intended.
- [ ] Ask YouAI to call a test contact; verify the approval card shows the exact contact and full number.
- [ ] Reject once and verify no call handoff occurs.
- [ ] With a call awaiting approval, press Stop and verify the prepared call is discarded and no call handoff occurs.
- [ ] Approve once and verify macOS opens the configured `tel:` handler; do not interpret that as proof the call connected.
- [ ] If macOS offers limited Contacts access, verify only shared contacts appear in search and Settings displays “Limited”.
- [ ] Deny Contacts permission in System Settings and verify YouAI reports the missing permission without attempting to bypass it.

## 6. WhatsApp — test only with a self-chat or designated test contact

- [ ] Find and launch WhatsApp using its returned bundle identifier.
- [ ] Inspect the app and select a self-chat/test contact; verify the selected conversation label before messaging or attaching.
- [ ] Select a harmless small test PDF or image from the user-authorized folder and verify the local thumbnail, filename, type and size appear in the approval card.
- [ ] Separately ask YouAI to copy a file reference to the clipboard (not as part of a WhatsApp send); approve it and verify filename and size are shown, with no upload occurring.
- [ ] Verify generic Command+V and Paste controls are blocked in WhatsApp Desktop/Web; the clipboard contents must remain unchanged during normal browsing.
- [ ] Verify only conversation rows/cells and allowlisted navigation buttons can be clicked; unknown/icon-only buttons, menu items, Send/Attach/Upload and file-picker controls are blocked before approval.
- [ ] Confirm generic clicks on Send, Share, Forward, Attach, Upload, Call, Pay, Book and Submit controls are blocked, and Return/Space shortcuts are unavailable.
- [ ] Stage a harmless test message to the self-chat. Verify the full exact recipient/message approval appears and the message is not sent before approval.
- [ ] Reject a staged message and verify its exact draft is cleared only if unchanged; confirm an existing unsent draft is never overwritten.
- [ ] Approve one test message. Verify the selected conversation and composer are re-checked, the dedicated Send action runs once, and the exact message becomes visible. Change the selected chat or edit the composer while approval is pending and verify sending is blocked.
- [ ] Stage a test attachment with a caption. Verify the local thumbnail/filename/type/size/recipient/caption are shown before clipboard mutation and final approval.
- [ ] Approve the test attachment. Verify YouAI rechecks WhatsApp is still the frontmost app immediately before pasting; if focus changes, it restores the clipboard and does not paste/send. Verify WhatsApp shows the exact filename preview before Send, the clipboard is restored if unchanged; if any clipboard item/type cannot be fully snapshotted or the clipboard changes during snapshot, verify the operation aborts before clearing it; if restoration fails, verify Send does not run; the dedicated Send action runs once; and the filename/caption appear in the intended conversation.
- [ ] Simulate an unrecognized preview or uncertain send; verify YouAI does not press Send when preview is not verified and never retries after an uncertain send. Inspect the target app manually before any new attempt.
- [ ] Create two test Contacts with the same display name but different numbers; verify YouAI shows both candidates and requires the exact contact_id + phone_index selection. Then create two different Contacts with the same phone number; verify both remain separate choices and are not merged. Verify the selected phone suffix is bound to approval and the visible WhatsApp row; if it cannot be matched, verify the send fails closed. Do not test with a real recipient or sensitive attachment.
- [ ] With WhatsApp behind another app, stage and approve a harmless self-chat message; verify the background-first Accessibility path sends and verifies it without changing the frontmost app. If draft staging fails, verify no Send action is attempted and the draft is inspected; if Send is rejected, verify an uncertain outcome and manual inspection before any retry. It must not auto-activate or retry.
- [ ] Verify attachment sending may activate WhatsApp because its dedicated file-reference paste path requires foreground interaction; ensure this is clearly disclosed before approval.

## 6A. Durable at-most-once journal

- [ ] Start a side-effect action and force-quit YouAI while it is being staged or executed. On relaunch, verify a prepared side-effect intent is marked uncertain/manual-reconciliation and cannot be safely restarted.
- [ ] Ask YouAI to repeat the exact same side-effect within the same task. Verify the encrypted SHA-256 intent digest blocks it before any second staging or execution.
- [ ] Verify the encrypted task journal is writable before the action begins. Simulate a storage-write failure and confirm YouAI refuses to stage or execute the action.
- [ ] Verify the journal stores only the digest and safe action metadata, never the recipient, message body, full phone number, file path or file contents.

## 6B. Background focus preservation

- [ ] Keep a different app frontmost while YouAI stages and sends a harmless WhatsApp self-chat message. Confirm the frontmost process remains unchanged throughout.
- [ ] Switch focus during staging and again during the send attempt. Confirm YouAI stops before Send if the change is detected before the action; if it changes after the action, report an uncertain outcome and never retry automatically.
- [ ] If background Accessibility is rejected by WhatsApp, confirm YouAI asks for manual inspection and does not automatically activate WhatsApp or switch to foreground automation.

## 6C. Concurrent read-only tasks

- [ ] Start one interactive task, then submit two independent read-only tasks. Verify both appear as separate background task cards and run concurrently with isolated conversation histories.
- [ ] Submit a third read-only task while both worker slots are occupied. Verify it is queued instead of exceeding the two-worker limit.
- [ ] Pause, resume and cancel each worker independently. Verify cancelling one worker does not cancel or alter the other worker or the interactive task.
- [ ] Ask a worker to send a WhatsApp message, place a call, open an app/file/URL, read file contents, or change data. Verify the worker refuses before preparing or executing the action and directs the user to the interactive session.
- [ ] Verify completed worker summaries return to the main chat and worker conversations are not persisted as the main conversation.
- [ ] Interrupt a read-only worker before it starts and verify its task-history entry is not offered for Safe Resume into the interactive session.

## 7. Privacy and recovery

- [ ] Confirm encrypted conversation history is off by default.
- [ ] Enable it, send a harmless message, quit and relaunch; verify history restores.
- [ ] Clear the conversation and verify the saved encrypted history is removed.
- [ ] Open the local action audit log; verify it contains tool/time/outcome only and no message text, recipient, file content or absolute path.
- [ ] Confirm the API key is stored in Keychain, not UserDefaults or the repository.

## 8. Task queue

- [ ] Start a harmless task, then enter two more prompts while it is running; verify they appear in FIFO order in the queue.
- [ ] Remove one queued prompt and verify it does not execute.
- [ ] Clear the remaining queue and verify no queued prompt starts.
- [ ] Queue a harmless task during an approval wait; verify it does not bypass or replace the pending approval.
- [ ] Leave one harmless task queued, quit YouAI, relaunch, and verify the encrypted queued prompt is restored in FIFO order but is not automatically replayed; select Start next task to run it.
- [ ] Start a queued task and immediately force-quit during the queue-to-active transition; verify the task appears either in the waiting queue or as one interrupted history record, never both and never lost silently.
- [ ] Pause one queued prompt, let the active task finish, and verify later runnable prompts may proceed while the paused prompt stays queued.
- [ ] Resume the paused prompt while idle and verify it starts; verify queued prompts can also be cancelled independently.
- [ ] Pause a queued prompt, quit and relaunch YouAI, verify its Paused state is restored and it remains idle until the user resumes it.
- [ ] Remove one restored queued task and verify the removal persists after another relaunch; repeat with Clear queue.
- [ ] Clear task history and queue from Settings while the chat panel is open; verify the in-memory queue UI also clears immediately and no cleared task starts.
- [ ] Interrupt a task before it calls any tool, relaunch, open Settings → Recent tasks, choose Review & Resume, inspect the exact saved prompt, and confirm it starts as a new task only after selecting Resume from Start.
- [ ] Interrupt a task after it enters tool execution or approval, relaunch, and verify no Resume button is offered.

## 9. Task completion notifications

- [ ] Verify active task Pause, Resume and Cancel controls. Pause during a provider request and confirm it pauses before the next action; cancel while paused and confirm it terminates safely.
- [ ] Relaunch after an in-flight checkpoint and confirm the task is marked interrupted/uncertain, shows “Check target app”, and is never automatically replayed.
- [ ] Ask YouAI to repeat the same approved side effect in the same task. Verify the encrypted idempotency digest blocks it before staging/execution. Verify a storage-write failure also blocks the action.
- [ ] With another app frontmost, verify WhatsApp text staging/sending never activates WhatsApp or changes the frontmost app. Simulate/follow a focus change and verify YouAI aborts or reports uncertainty without retrying.

- [ ] In System Settings, allow YouAI notifications; complete a harmless task and verify one notification appears while the session is unlocked.
- [ ] Click “Open Result” on a task notification; verify the assistant activates and scrolls to the matching task's final response, even if a later task has been added to chat. For an open URL result, verify the exact URL opens; for an authorized local file result, verify Finder reveals that exact file.
- [ ] Verify clicking a notification does not replay the completed task or execute a new action.
- [ ] Disable task notifications in YouAI Settings; verify no new task notification is delivered.
- [ ] Keep notifications enabled but disable spoken completion announcements; verify the notification remains and speech does not play.
- [ ] Disable both channels; verify neither notification nor speech is produced.
- [ ] Deny YouAI notification permission in macOS; verify task completion still works and no repeated permission prompt or crash occurs.
- [ ] Lock the Mac before a harmless task completes; verify YouAI suppresses its completion notification and stops speech when the lock event is observed.
- [ ] Unlock the Mac and complete another harmless task; verify announcements resume.
- [ ] Review macOS notification preview/lock-screen settings separately: YouAI suppresses announcements when it observes the locked session, but cannot override macOS presentation of notifications already delivered.

## Acceptance result

Record the macOS version, Mac model, Xcode version, FreeLLMAPI Desktop version, each failed step, and relevant sanitized logs. Never include API keys, document contents, private recipient details or full local paths in bug reports.
