# YouAI implementation status

## Implemented in the current native-app foundation

- SwiftUI/AppKit floating-panel app target, generated with XcodeGen.
- Menu-bar item with Show YouAI and Quit controls.
- Mascot states for greeting, thinking, working, approval, success and error.
- Text chat with in-memory conversation context.
- FreeLLMAPI Desktop Chat Completions client using the local desktop endpoint, model `auto`, and Bearer unified-key authentication.
- API key storage in macOS Keychain; endpoint/model preferences in UserDefaults.
- Settings includes a live provider connection-test action.
- Basic function/tool-call request and response parsing.
- Stop-current-task control cancels provider requests and halts subsequent tools; the UI warns that an action already in progress may have completed.
- Local actions: launch an installed application and open an HTTP/HTTPS URL.
- Basic Accessibility inspection of a user-selected running app, returning control roles/labels without reading text-field contents.
- Approved clicks and exact-text entry into accessible controls; each UI mutation requires its own confirmation.
- Accessibility control metadata is sent to FreeLLMAPI; text-field contents are not read during inspection.
- User-selected folder access, filename search limited to that folder, and approved opening of search results.
- Approved extraction from UTF-8 text files (128 KB maximum) and PDFs (20 MB maximum, text extraction only); extracted content is sent to FreeLLMAPI only after explicit confirmation.
- Read-only file search executes only inside a folder explicitly selected by the user; file opening requires a separate approval.
- Filename search sends matching filenames and opaque IDs to FreeLLMAPI; absolute paths stay local. File contents are sent only through the separately approved read-file action.
- Choosing a replacement folder revokes the previous in-memory folder scope before the new selection dialog opens.
- Core risk policy, explicit task state machine and file-scope path validation (including symlink escape rejection).
- Push-to-talk speech capture; recording begins only after the microphone button is pressed, with separate starting/recording/processing states to prevent overlapping capture requests.
- Speech recognition explicitly requires on-device support; microphone audio is not sent to Apple or a remote speech service. Unsupported locales are blocked with a user-visible message.
- Optional spoken assistant responses and selectable Auto/Arabic/French/English speech recognition/output language using installed macOS voices.
- Visible recording/recognition status and microphone/speech permission descriptions.
- Optional launch-at-login registration through `SMAppService`.

## Automated verification

- 19 core unit tests pass using Swift 6.2.1 on Linux, covering approval policy, task-state transitions, file-scope boundaries and endpoint transport security.
- GitHub Actions is configured to run Swift package build/tests, generate the Xcode project, and build/test the macOS app on a macOS runner.
- The latest GitHub Actions attempt was cancelled before producing build/test results; macOS CI is not green yet.
- No live FreeLLMAPI call or macOS runtime behavior has been verified on the user's M1 Mac.

## Not yet implemented or verified

- Live FreeLLMAPI connection, including function/tool-call compatibility against the user's installed version.
- Image/OCR extraction, richer document formats, attachment preparation and secure file transfer.
- Robust multi-step Accessibility automation, window targeting, keyboard shortcuts and recovery.
- macOS build/runtime verification of the Accessibility integration and TCC permission flow.
- Unified permission dashboard and just-in-time flows for remaining capabilities; only the Accessibility status indicator/settings shortcut is implemented.
- Targeted Apple Events/Automation integrations.
- Browser page interaction beyond opening a URL.
- WhatsApp recipient resolution, attachment preparation, send confirmation and post-send verification.
- Persistent conversation history, streaming, cancellation and robust retries.
- Verify speech output voice availability and quality on the M1 Mac; validate Moroccan Darija transcription quality.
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
