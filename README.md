# YouAI

Your personal native macOS AI desktop assistant for Apple Silicon.

YouAI combines:
- **AI brain:** any OpenAI-compatible Chat Completions provider; FreeLLMAPI Desktop is the default local provider.
- **Local execution:** native macOS capabilities with explicit permission boundaries.
- **Interface:** a compact always-visible floating mascot launcher plus a separate chat window; both can be repositioned and remember their positions.
- **Interaction:** English-only text chat, push-to-talk voice input, optional spoken assistant replies, and task-completion notifications with spoken announcements while the user's session is active and unlocked. Speech supports automatic language selection or a fixed Darija, French or English preference. Speech recognition is on-device only; unsupported locales are blocked rather than sent to a speech service.

## Product principles

1. Local-first execution: files, accessibility and app automation stay on the Mac.
2. Least privilege: request macOS permissions only when a feature needs them.
3. Human approval: sending messages/files, deleting data, publishing, purchases, and other external or destructive actions require confirmation.
4. Transparent operation: show the current task, planned actions, permission state, and result.
5. No hidden listening: microphone capture starts only after the user presses the push-to-talk control.
6. Minimal local action audit: timestamps, tool names and outcomes only; tool arguments, message bodies, recipients, file contents and absolute paths are excluded. The separate encrypted task-history title may retain a capped portion of the original prompt.
7. Conversation history is off by default; when enabled, it is AES-GCM encrypted with a Keychain-held key and can be cleared from the chat window.

## Requirements

- macOS 14 or later
- Xcode 16 or later
- Swift 6
- Apple Silicon recommended (arm64)

## Build the native app

Install XcodeGen once:

```sh
brew install xcodegen
```

Build the unsigned Release app bundle and run the portable core tests:

```sh
bash scripts/build-macos.sh
```

The script runs `xcodegen generate`, `swift test`, and an Xcode Release build, then copies `YouAI.app` into `dist/`. Launch it with:

```sh
bash scripts/run-macos.sh
```

Or use `make build`, `make run`, and `make test`. The local build is unsigned and intended for testing; signing and notarization are separate release steps.

## Provider API

You can use any provider that implements the OpenAI-compatible Chat Completions API. The default configuration targets FreeLLMAPI Desktop running on the same Mac:

- Endpoint: `http://127.0.0.1:31415/v1/chat/completions`
- Model: `auto`
- Authentication: unified key from FreeLLMAPI Desktop, sent as `Authorization: Bearer <key>`
- API key storage: macOS Keychain
- Transport security: HTTP only to loopback `127.0.0.1`; remote endpoints must use HTTPS

Assistant Settings lets you change the endpoint/model, save or clear the key, and test the live connection. The client retries transient network failures and HTTP 429/5xx responses with bounded backoff. Do not put API keys in source control. The official FreeLLMAPI API reference documents Chat Completions and Bearer authentication: https://github.com/emmgmm/FreeLLMAPI/blob/main/docs/en/api/01-rest-api.md

## Current capability boundary

Routine, reversible local actions run automatically once requested: launching an app, opening a URL, navigating with Accessibility, entering requested draft text, and opening a file from the user-selected folder. Destructive actions, outgoing calls, explicitly requested clipboard file references, and disclosure of selected file contents require explicit approval. Folder access is session-scoped and does not grant whole-disk search. Search results send only matching filenames and opaque file IDs to FreeLLMAPI; absolute paths stay on the Mac. File contents are sent only if you separately approve the read-file action.

YouAI can list running apps, find installed apps by name, inspect a specifically identified running app without a manual app picker, and request graceful quit after approval (never force-quit). Basic Accessibility clicks and text entry run automatically for routine controls after macOS Accessibility permission is granted; destructive controls require approval. Generic clicks on controls that send, share, publish, forward, attach, upload, call, pay, purchase, book, reserve, confirm, subscribe or submit, and generic Return/Space shortcuts, remain blocked unless a dedicated action workflow provides final confirmation. Accessibility inspection sends visible control labels/roles to the configured AI provider, but does not read text-field values. Contacts search uses the macOS Contacts permission and returns matching names plus masked phone suffixes; full numbers stay local. Outgoing calls require a final confirmation showing the exact contact and full number, then hand off to the macOS `tel:` handler. YouAI cannot confirm that the call connected. This macOS-only code still needs a successful build and runtime test on the target Mac. Dedicated WhatsApp text-message and attachment workflows are implemented in code: exact selected conversation and payload are bound to one final approval; message sending uses one dedicated Send action; attachments show a local preview when supported, fully snapshot all clipboard items/types before mutation, abort if any content cannot be restored or changes during snapshot, stop before Send if restoration fails, preserve user changes made during staging, verify the WhatsApp preview, send once and verify the result. Generic Send, Attach, Upload, Paste and file-picker controls remain blocked. Ambiguous UI and uncertain sends fail closed; no automatic retry occurs. Target-M1 verification is still required. Text messages attempt a background-first Accessibility path without activating WhatsApp; this is best-effort and an uncertain result requires manual inspection. Attachment staging still activates WhatsApp and uses a foreground clipboard/keystroke sequence. Robust multi-step automation and general browser interaction are not yet implemented. The provider integration is coded against Chat Completions, but still needs a live test against the user's running FreeLLMAPI Desktop instance, including function/tool-call compatibility.

Task completion announcements use macOS UserNotifications and the existing speech synthesizer. They are suppressed while the screen is locked. The app-lifetime task runner continues while the floating panel is collapsed or another app is active; active tasks support cooperative pause/resume/cancel. Encrypted history stores privacy-minimal step checkpoints, marks in-flight work uncertain after relaunch, and never automatically replays actions. Up to five queued prompts are encrypted and restored after relaunch, waiting for an explicit Start action; each queued prompt can be independently paused, resumed or cancelled while execution remains sequential; its paused state is encrypted and restored after relaunch. If you try to quit while work or queued prompts remain, YouAI warns first; quitting still stops the active task. See [docs/PROACTIVE_ASSISTANT.md](docs/PROACTIVE_ASSISTANT.md) for scope and next steps.

See [docs/REQUESTED_FEATURES.md](docs/REQUESTED_FEATURES.md), [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/ROADMAP.md](docs/ROADMAP.md), [docs/SECURITY.md](docs/SECURITY.md), and the [target-M1 acceptance checklist](docs/M1_ACCEPTANCE_TEST.md).

Do not mark macOS runtime behavior verified until it has been tested on the target Mac.
