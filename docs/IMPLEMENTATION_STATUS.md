# YouAI implementation status

## Implemented in the current native-app foundation

- SwiftUI/AppKit floating-panel app target, generated with XcodeGen.
- Menu-bar item with Show YouAI and Quit controls.
- Mascot states for greeting, thinking, working, approval, success and error.
- Text chat with in-memory conversation context.
- FreeLLMAPI Desktop Chat Completions client using the local desktop endpoint, model `auto`, and Bearer unified-key authentication.
- API key storage in macOS Keychain; endpoint/model preferences in UserDefaults.
- Basic function/tool-call request and response parsing.
- Two local actions: launch an installed application and open an HTTP/HTTPS URL.
- Explicit approval UI before either local action executes.
- Core risk policy and task state machine, including the normal chat-completion transition.
- Push-to-talk speech capture; recording begins only after the microphone button is pressed.
- Visible recording/recognition status and microphone/speech permission descriptions.
- Optional launch-at-login registration through `SMAppService`.

## Automated verification

- Core unit tests cover action-risk approval and task-state transitions.
- GitHub Actions is configured to run Swift package build/tests, generate the Xcode project, and build/test the macOS app on a macOS runner.
- A successful run for the current branch is still required before calling CI green.
- No live FreeLLMAPI call or macOS runtime behavior has been verified on the user's M1 Mac.

## Not yet implemented or verified

- Live FreeLLMAPI connection, including function/tool-call compatibility against the user's installed version.
- File search/open/attach workflows and user-selected folder access.
- Accessibility-based UI inspection and interaction.
- Targeted Apple Events/Automation integrations.
- Browser page interaction beyond opening a URL.
- WhatsApp recipient resolution, attachment preparation, send confirmation and post-send verification.
- Persistent conversation history, streaming, cancellation and robust retries.
- Spoken responses and validated Moroccan Darija transcription.
- Permission status dashboard and just-in-time permission flows.
- Duplicate-action prevention, action audit history and task recovery.
- Code signing, notarization, packaging and installer.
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
