# YouAI Architecture

## 1. Product boundary

YouAI is an independent native macOS desktop agent. It must remain usable when Codex or any development tool is closed.

The application has four cooperating layers:

1. **Presentation** — SwiftUI/AppKit floating mascot, chat panel, task timeline, settings and approval prompts.
2. **Orchestration** — conversation state, task planning, tool selection, approval checkpoints and cancellation.
3. **AI provider** — configurable OpenAI-compatible API client. FreeLLMAPI is the initial provider; endpoint and protocol compatibility must be verified before implementation is considered complete.
4. **Local capabilities** — narrowly scoped macOS services for app launching, file access, accessibility automation, browser interaction and push-to-talk audio capture.

## 2. Proposed module boundaries

- `YouAIApp`: app lifecycle, menu bar integration, launch-at-login registration.
- `YouAIUI`: mascot, chat, settings, task and approval views.
- `YouAICore`: domain models, task state machine, policies and orchestration contracts.
- `YouAIProvider`: provider protocol, API transport, streaming and error mapping.
- `YouAITools`: tool registry and capability interfaces.
- `YouAIMacOS`: macOS implementations using AppKit, Accessibility APIs, Apple Events and supported system frameworks.
- `YouAIStorage`: preferences, secure credential access and minimal conversation persistence.

Keep core policy logic independent of AppKit so it can be unit tested.

## 3. Task lifecycle

A task moves through explicit states:

`idle → planning → awaitingApproval (when required) → executing → succeeded | failed | cancelled`

A task may return to planning after a tool result. Every action has a typed input, a risk classification, an execution result and an audit event. Cancellation must stop future steps and any cancellable active operation.

## 4. Tool execution contract

Each tool declares:
- stable identifier and human-readable description;
- input schema and validation;
- required macOS capability/permission;
- risk level;
- whether explicit user approval is mandatory;
- execution and cancellation behavior.

The model proposes tool calls; the local policy engine validates them. The model must never grant itself permissions or bypass approval policy.

## 5. Provider integration

Use a provider protocol so the app is not coupled to one vendor. Keep API keys in macOS Keychain. Never commit credentials or log authorization headers. Verify FreeLLMAPI's supported endpoint, authentication header, model selection, streaming format and tool-calling schema before relying on them.

## 6. macOS integration

Use native frameworks and request permissions just in time:
- Accessibility only for UI automation.
- Automation/Apple Events only for the target app and feature that needs it.
- User-selected file URLs and security-scoped access where appropriate.
- Microphone access only when push-to-talk starts.

Avoid Full Disk Access as a default requirement. Explain each permission in the UI and provide a route to System Settings.

## 7. Delivery approach

Build and test in small vertical slices. Keep provider networking, policy logic and macOS automation independently testable. The final acceptance run must happen on the user's M1 Mac because this environment cannot validate the local macOS permission prompts or actual desktop automation.
