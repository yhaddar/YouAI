# YouAI implementation status

## Native app foundation branch

Implemented in code:
- Native SwiftUI/AppKit floating-panel app target, generated with XcodeGen.
- Mascot badge with greeting, thinking, success and error expressions; working and approval states are reserved for the agent workflow.
- Text chat with in-memory conversation context.
- FreeLLMAPI Desktop local Responses API client, defaulting to `http://127.0.0.1:31415/v1/responses` and model `auto`.
- Push-to-talk speech capture: recording starts only after the microphone button is pressed and stops when pressed again.
- Visible microphone/recognition status and macOS microphone/speech permission descriptions.
- Optional launch-at-login registration through `SMAppService`.
- Core action-risk policy and explicit task state-transition validation.

Automated verification completed in this environment:
- 8 `YouAICore` unit tests passed using Swift 6.2.1 on Linux.
- This verifies the platform-independent policy/state logic only.
- GitHub Actions runs are currently being cancelled before a runner starts; there is no macOS CI result yet.

Not yet implemented or verified:
- Live FreeLLMAPI connection and Responses API compatibility on the user's Mac.
- Responses API function/tool calling and local tool execution.
- Approval UI wired to real tool execution.
- App/window/file/browser automation and WhatsApp workflow.
- Voice transcription quality for Moroccan Darija and spoken responses.
- Persistent conversation history.
- macOS Xcode build, microphone prompts, Accessibility/Automation permission flows and floating-window runtime behavior.
- Code signing, notarization, packaging and installer.

## Local verification

On the target Mac:
```sh
brew install xcodegen
xcodegen generate
swift test
xcodebuild -project YouAI.xcodeproj -scheme YouAI -configuration Debug -destination 'platform=macOS' build
```

Do not mark macOS runtime behavior verified until it has been tested on the target Apple Silicon Mac.
