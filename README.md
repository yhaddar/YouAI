# YouAI

Your personal native macOS AI desktop assistant for Apple Silicon.

YouAI combines:
- **AI brain:** FreeLLMAPI Desktop local Responses API.
- **Local execution:** native macOS capabilities with explicit permission boundaries.
- **Interface:** persistent floating mascot and chat panel.
- **Interaction:** text chat, with push-to-talk planned for a later milestone.

## Product principles

1. Local-first execution: files, accessibility and app automation stay on the Mac.
2. Least privilege: request macOS permissions only when a feature needs them.
3. Human approval: sending messages/files, deleting data, publishing, purchases, and other external or destructive actions require confirmation.
4. Transparent operation: show the current task, planned actions, permission state, and result.
5. No hidden listening: microphone capture will start only after the user presses the push-to-talk control.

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

Generate the Xcode project and build:

```sh
xcodegen generate
xcodebuild -project YouAI.xcodeproj -scheme YouAI -configuration Debug -destination 'platform=macOS' build
```

Run the core unit tests:

```sh
swift test
```

## FreeLLMAPI Desktop

Start FreeLLMAPI Desktop on the same Mac. YouAI defaults to the existing local provider configuration:

- Endpoint: `http://127.0.0.1:31415/v1/responses`
- Model: `auto`
- Protocol: OpenAI-compatible Responses API
- Standard OpenAI Authorization header: not sent (the existing provider configuration uses `requires_openai_auth=false`).

You can change the endpoint and model in YouAI Settings. The provider's exact response/tool-calling compatibility still needs live integration testing.

## Development status

See [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/ROADMAP.md](docs/ROADMAP.md), and [docs/SECURITY.md](docs/SECURITY.md).

Do not place API keys in source control. Do not mark macOS runtime behavior verified until it has been tested on the target Mac.
