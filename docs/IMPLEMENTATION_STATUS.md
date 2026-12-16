# YouAI implementation status

## Native app foundation branch

Implemented in this slice:
- SwiftUI chat window hosted in a floating AppKit panel.
- Basic conversation UI and explicit thinking/ready state.
- Configurable OpenAI-compatible Chat Completions endpoint and model.
- API key stored in macOS Keychain (not UserDefaults or source control).
- Optional launch-at-login registration through SMAppService.
- macOS 14+ Swift Package executable target.

Not yet implemented:
- Streaming responses and conversation history persistence.
- Provider-specific FreeLLMAPI endpoint/model verification.
- Mascot animation and full expression/state system.
- Push-to-talk and speech output.
- Tool registry, local execution and approval workflow UI.
- Accessibility/Automation permission onboarding.
- Packaging, signing, notarization and installer.

## Verification

Run on an Apple Silicon Mac with Xcode command-line tools:
```sh
swift test
swift build
```

The GitHub Actions workflow is the source of CI verification. Do not mark macOS runtime behavior verified until tested on the target Mac.
