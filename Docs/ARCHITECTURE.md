# Architecture
AppContainer wires a main actor coordinator and SwiftUI panel to a Foundation capture use case. SystemIntegration owns global mouse monitoring, serialized AX IPC and optional clipboard access. Only values cross isolation boundaries.

## Phase 1

AppContainer injects an Ollama provider and a bounded actor cache into LookupVocabulary. AppCoordinator owns the current capture task and checks the application and request ID after asynchronous work. LookupViewModel converts service failures to panel states. The panel owns the speech synthesizer. The cache key includes the entire request, provider, model and prompt revision.

The AX worker requests a bounded range around the selection when supported. The fallback isolates a sentence from the hit static text element only when the selection is unambiguous. Clipboard capture supplies no context. No page URL, application identifier or clipboard snapshot goes to Ollama.
