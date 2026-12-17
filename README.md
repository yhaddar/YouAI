# YouAI

Your personal native macOS AI desktop assistant for Apple Silicon.

YouAI combines:
- **AI brain:** FreeLLMAPI Desktop through its OpenAI-compatible Chat Completions API.
- **Local execution:** native macOS capabilities with explicit permission boundaries.
- **Interface:** a compact always-visible floating mascot launcher plus a separate chat window; both can be repositioned and remember their positions.
- **Interaction:** text chat, push-to-talk voice input and optional spoken assistant replies. Speech recognition is on-device only; unsupported locales are blocked rather than sent to a speech service.

## Product principles

1. Local-first execution: files, accessibility and app automation stay on the Mac.
2. Least privilege: request macOS permissions only when a feature needs them.
3. Human approval: sending messages/files, deleting data, publishing, purchases, and other external or destructive actions require confirmation.
4. Transparent operation: show the current task, planned actions, permission state, and result.
5. No hidden listening: microphone capture starts only after the user presses the push-to-talk control.
6. Minimal local audit: action timestamps, tool names and outcomes are stored locally; message text, file contents, recipients and absolute paths are excluded.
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

## FreeLLMAPI Desktop

Start FreeLLMAPI Desktop on the same Mac. YouAI uses the OpenAI-compatible Chat Completions endpoint:

- Endpoint: `http://127.0.0.1:31415/v1/chat/completions`
- Model: `auto`
- Authentication: unified key from FreeLLMAPI Desktop, sent as `Authorization: Bearer <key>`
- API key storage: macOS Keychain
- Transport security: HTTP only to loopback `127.0.0.1`; remote endpoints must use HTTPS

YouAI Settings lets you change the endpoint/model, save or clear the key, and test the live connection. The client retries transient network failures and HTTP 429/5xx responses with bounded backoff. Do not put API keys in source control. The official FreeLLMAPI API reference documents Chat Completions and Bearer authentication: https://github.com/emmgmm/FreeLLMAPI/blob/main/docs/en/api/01-rest-api.md

## Current capability boundary

The current agent can request approval to launch an installed macOS application, open an HTTP/HTTPS URL, choose a folder, search filenames only inside that user-selected folder, and open a selected result after approval. It can also extract text from selected UTF-8 text files and PDFs, but only after a separate approval that explicitly warns the content will be sent to FreeLLMAPI. Folder access is session-scoped and does not grant whole-disk search. Search results send only matching filenames and opaque file IDs to FreeLLMAPI; absolute paths stay on the Mac. File contents are sent only if you separately approve the read-file action.

YouAI can list running apps, find installed apps by name, launch them after approval, and request graceful quit after approval (never force-quit). Basic Accessibility inspection, approved non-Send control clicking/text entry, and a small allowlist of approved keyboard shortcuts (Tab, Escape, Command+A, Command+V) are implemented for a running app the user selects, after macOS Accessibility permission is granted. Generic clicks on controls labelled Send/Envoyer/Submit and generic Return/Space shortcuts are blocked until a dedicated workflow can show the exact recipient and message in its approval. Inspection requires approval before UI labels/roles are sent to FreeLLMAPI and does not read text-field values. This macOS-only code still needs a successful build and runtime test on the target Mac. The first WhatsApp building blocks are present: YouAI can find installed apps by name, copy a selected file reference to the clipboard after approval, and send allowlisted shortcuts (including paste) to the selected app after approval. This is not a completed or verified WhatsApp send workflow; the full recipient-selection, attachment-preview, final Send approval and post-send verification sequence still needs end-to-end testing on the target Mac. Robust multi-step automation and general browser interaction are not yet implemented. The provider integration is coded against Chat Completions, but still needs a live test against the user's running FreeLLMAPI Desktop instance, including function/tool-call compatibility.

See [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/ROADMAP.md](docs/ROADMAP.md), [docs/SECURITY.md](docs/SECURITY.md), and the [target-M1 acceptance checklist](docs/M1_ACCEPTANCE_TEST.md).

Do not mark macOS runtime behavior verified until it has been tested on the target Mac.
