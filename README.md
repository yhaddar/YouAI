# YouAI

Your personal macOS AI desktop assistant for Apple Silicon.

YouAI combines:
- **AI brain:** OpenAI-compatible Responses API through a configurable provider (initially FreeLLMAPI).
- **Local execution:** native macOS capabilities with explicit permission boundaries.
- **Interface:** persistent floating mascot with expressive states.
- **Interaction:** text chat and push-to-talk voice input.

## Product principles

1. Local-first execution: files, accessibility and app automation stay on the Mac.
2. Least privilege: request macOS permissions only when a feature needs them.
3. Human approval: sending messages/files, deleting data, purchases, and other external or destructive actions require confirmation.
4. Transparent operation: show the current task, planned actions, permission state, and result.
5. No hidden listening: microphone capture starts only after the user presses the push-to-talk control.

## Development status

This repository was empty at project start. The first milestone is the native macOS foundation and a safe, testable agent architecture.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/ROADMAP.md](docs/ROADMAP.md), and [docs/SECURITY.md](docs/SECURITY.md).

## Requirements

- macOS 14 or later (initial target; validate against the user's actual macOS version)
- Xcode 16 or later
- Swift 6
- Apple Silicon recommended; target arm64

## Build

Open `YouAI.xcodeproj` in Xcode once the Xcode project is generated, or use the Swift package during early development:

```sh
swift test
swift build
```

Do not place API keys in source control. Configure the provider endpoint and key in YouAI's Settings UI / macOS Keychain.
