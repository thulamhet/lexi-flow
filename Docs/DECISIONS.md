# Decisions
Local unsandboxed development with hardened runtime. Apple lists assistive AX access as incompatible with App Sandbox. No distribution decision yet. Observe mouse only. Clipboard use requires explicit opt-in. No storage of selections, analytics or network.

## Phase 1

Keep Apple Development signing stable across generated projects. Use local Qwen3 4B by default on the 16 GB test Mac. Require installed model discovery before inference. Reject redirects and cloud aliases identified by the server. Use a JSON schema and validate each response before caching. A single retry is allowed on connection loss or HTTP 503. Model selection persists locally. Vocabulary persistence remains in Phase 2.

Local saves require the full validated result and an explicit click. This keeps incomplete inferences out of the library. Conservative gloss matching can separate paraphrases. Private CloudKit requires a signed entitlement and explicit opt-in at launch. Both modes use the same named SwiftData store. LocalVocabulary URLs disable network sync. Opt-in live tests explicitly construct separate CloudKit containers.

Apple Intelligence is optional on macOS 26 and newer. Check device availability and Vietnamese support before use. The provider uses a fresh on-device session per lookup, typed generation and shared output validation. No automatic failover. Provider choice is device-local.

Dictionary lookup precedes local AI. A sole Vietnamese gloss takes precedence for the displayed and saved meaning. With multiple senses AI can propose a different contextual gloss. Dictionary rows stay available independently. A dictionary may omit senses, and the model may still generate incorrect examples. Offline-only mode skips inference even on a miss. This supersedes the earlier full-response requirement for dictionary saves.

Statistics count distinct entry IDs by local creation day. A second meaning of the same word gets its own flashcard. Typed practice stays ephemeral. Explicit recall ratings update FSRS.

Use FSRS-6 with fixed 90% desired retention, no random interval fuzz, 1 and 10 minute learning steps, a 10 minute relearning step and a 36,500 day cap. At 90% retention the unrounded review interval in days equals stability. Elapsed days are complete 24-hour periods. Compare against [py-fsrs 6.3.4](https://pypi.org/project/fsrs/6.3.4/) with fuzz disabled. Python is only used to generate reference values outside the app. Preserve this parameter set for event replay if future schedules use different versions.

## Swift scheduler dependency

Pin swift-fsrs 6.0.0 in project.yml and commit Package.resolved. Select defaultWv6 explicitly because the default constructor uses FSRS-5. The package computes stability, difficulty and learning transitions. The adapter passes a synthetic last review exactly the number of completed 24-hour periods before the rating to avoid a UTC midnight increment. It retains the 330 and 600 second Hard intervals for the two learning steps. At 90% retention it rounds stability to the nearest even day on ties and caps at 36,500 days, preserving the previous policy when rating intervals coincide. Revisit this conversion before changing retention.

The package rounds intermediate values to eight decimals. Test exact deadlines and allow small errors in the ten-rating reference sequence. Future very long sequences can diverge near rounding thresholds. Avoid rebuilding existing snapshots on upgrade.

Use saved source sentences for cloze prompts. Accept the captured inflection, even if it differs from the dictionary lemma. An alternative answer can fit the sentence, so only the learner's explicit rating updates FSRS. Missing or unusable context falls back to recognition to keep every due card accessible.

Keep the original sense UUID when editing. Reject collisions on normalized lemma, part of speech and gloss instead of merging independent review histories. An optional manuallyEdited flag prevents automatic enrichment from replacing user edits. Existing records without this flag retain the previous enrichment behavior.

Credit a new word on the first recorded FSRS rating for its entry. Further ratings and other senses still count toward daily activity. One rating maintains the streak so learners can focus on older cards. Changing the target never changes the streak or limits the FSRS queue. Compute streaks using local calendar days, including daylight saving transitions. Reuse retained events so deletions also remove their contribution to past activity.

Once sync has been enabled, remember that choice of replay strategy in local defaults even after disabling sync. Imported snapshots can represent different branches of a review history. Derive schedules from distinct rating UUIDs ordered by timestamp then UUID, including when submitting a new rating. Never write a replacement snapshot just because an import finished. Local-only installations keep the snapshot fast path. An import can temporarily expose incomplete history until later batches arrive. LibraryGroups presents independent saves with matching normalized lemma, part and gloss as one card. The lexicographically smallest UUID identifies each group. Map each rating to the representative sense only in memory, preserving event UUIDs. Prefer manual corrections, then recent content and an available example. A favorite on any copy makes the entry a favorite. Avoid destructive merges during partial imports so later contexts and ratings still have a parent. A newly imported copy can change the representative UUID. Stale review submissions must reload. CloudKit handles concurrent edits to the same record.
