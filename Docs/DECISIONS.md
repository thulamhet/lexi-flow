# Decisions
Local unsandboxed development with hardened runtime. Apple lists assistive AX access as incompatible with App Sandbox. No distribution decision yet. Observe mouse only. Clipboard use requires explicit opt-in. No storage of selections, analytics or network.

## Phase 1

Keep Apple Development signing stable across generated projects. Use local Qwen3 4B by default on the 16 GB test Mac. Require installed model discovery before inference. Reject redirects and cloud aliases identified by the server. Use a JSON schema and validate each response before caching. A single retry is allowed on connection loss or HTTP 503. Model selection persists locally. Vocabulary persistence remains in Phase 2.
