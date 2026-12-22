# Decisions
Local unsandboxed development with hardened runtime. Apple lists assistive AX access as incompatible with App Sandbox. No distribution decision yet. Observe mouse only. Clipboard use requires explicit opt-in. No storage of selections, analytics or network.

## Phase 1

Keep Apple Development signing stable across generated projects. Use local Qwen3 4B by default on the 16 GB test Mac. Require installed model discovery before inference. Reject redirects and cloud aliases identified by the server. Use a JSON schema and validate each response before caching. A single retry is allowed on connection loss or HTTP 503. Model selection persists locally. Vocabulary persistence remains in Phase 2.

Local saves require the full validated result and an explicit click. This keeps incomplete inferences out of the library. Conservative gloss matching can separate paraphrases. CloudKit is disabled until signing entitlements and cross-device reconciliation are ready.

Apple Intelligence is optional on macOS 26 and newer. Check device availability and Vietnamese support before use. The provider uses a fresh on-device session per lookup, typed generation and shared output validation. No automatic failover. Provider choice is device-local.

Dictionary lookup precedes local AI. A sole Vietnamese gloss takes precedence for the displayed and saved meaning. With multiple senses AI can propose a different contextual gloss. Dictionary rows stay available independently. A dictionary may omit senses, and the model may still generate incorrect examples. Offline-only mode skips inference even on a miss. This supersedes the earlier full-response requirement for dictionary saves.

Statistics count distinct entry IDs by local creation day. A second meaning of the same word gets its own flashcard. Session results stay ephemeral until review event reconciliation and scheduling are implemented.
