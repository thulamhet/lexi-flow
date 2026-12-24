# Progress
Phase 0 in development.

2026-12-21 — macOS 27.2.1 arm64, Xcode 27.2. Debug launch smoke check and Release build succeeded. Four Swift Testing tests passed (validation, cancellation, synthetic secondary screen geometry, private pasteboard restoration). External AX behavior, real Copy, browser compatibility, macOS 14 runtime and performance remain unverified. No URL or sentence extraction yet. PID checks alone cannot detect all same-browser tab changes. Next step is the manual matrix in CAPTURE_COMPATIBILITY.md.

## Phase 1 · 2026-12-21

Installed Ollama and qwen3:4b locally on M1 16 GB. Debug and Release built with Apple Development signing. Accessibility persisted across rebuilds. All 11 automated tests passed. Edge smoke tests on two synthetic local pages showed the correct sentence, Vietnamese sense, IPA, estimated level, examples and study lists. A repeat hit returned immediately. Study4 capture was separately verified in Phase 0. Full Study4 inference and audible speech still need manual confirmation.

Prompt revision 3 returned 10 validated replies on the 10 synthetic samples. Eight matched a reference substring. This is not a measure of translation accuracy. Responses took 8.25–10.26 seconds, median about 9.0 seconds. Review heavy traffic (congestion is narrower) and charge visitors (the museum collects the fee, it does not pay it). One UI example translated mud as clay. Treat examples as suggestions. Next priorities are latency and semantic quality.

## 2026-12-22 · Time to first meaning

Qwen3 4B on M1 16 GB, model resident, prompt 6. All ten synthetic samples produced an early meaning in 0.81–1.07 s (median 0.93 s). Complete responses took 8.87–12.38 s. All passed structural validation. Eight matched reference substrings. Review heavy traffic and bear in mind. This is a small local benchmark, excluding cold loads.

The TextEdit panel showed ngân hàng for “The bank approved her loan.” about 0.99 and 1.11 s after the second mouse-up in two runs. The Edge fixture exposed only AXScrollArea in this run, so browser display timing remains unverified. Debug tests 13/13, Release build passed.

## 2026-12-22 · Phrase lookup

Option on drag release requests the selection. The focused web area can supply the complete phrase across inline nodes or when its direct parent is the hit scroll area. Tested on Edge local HTML. “take into account” displayed “xem xét” with sentence context in plain text and without context across italic text. Double-click on bank showed ngân hàng in 1.18 s and details in 9.70 s. 14 tests passed and Release built. Study4 and the scroll-only fallback remain unverified end to end.

## 2026-12-22 · Local vocabulary library

Debug and Release passed, including 17 tests. An isolated macOS UI run pressed Lưu từ and verified the saved meaning and source section. The installed app retained Accessibility permission. The first-save refresh fix has a separate integration test. No user library was seeded.

## 2026-12-22 · Apple Intelligence comparison

On this M1 16 GB Mac the default on-device Apple model reported available and supported vi-VN. The CLI used the ten synthetic requests from EVALUATION.json once per provider without the app cache. The Qwen3 4B reference is the earlier warm run with prompt 6. A fresh Ollama run had a discovery timeout and the retry was interrupted during unusually slow concurrent requests. The measurements below are from different sessions, so they are directional.

| Provider | Median first meaning | Median full response | Valid responses | Keyword matches |
| --- | ---: | ---: | ---: | ---: |
| Apple on device | 2.43 s | 7.92 s | 10/10 | 7/10 |
| Qwen3 4B | 0.93 s | 9.96 s | 10/10 | 8/10 |

Apple's first preview took 6.73 s. It distinguished both senses of bank and address, but translated issue permits as xuất phát and gave /bɛə/ for the whole phrase bear in mind. The keyword count is not a quality score. No comparable peak memory or formal IPA accuracy measurement was obtained. Ollama reported a 2.7 GB model allocation. Keep Qwen as the default for preview speed. Apple Intelligence is opt-in.

## 2026-12-22 · Thích Học SQLite

155,139 entries, 147,192 distinct headwords and 285,412 distinct normalized search forms. SQLite integrity check passed. On the development Mac, 100 indexed reads across five queries measured median 0.27 ms and p95 0.89 ms excluding UI and capture. TextEdit showed sứa after 0.43 s on a successful retry following a blocked selection. With the original bottle sentence, raw previews were sứa (Qwen3 4B) and sứa biển (Apple). Both final grounded meanings were sứa. Debug tests passed 24/24 including offline disk persistence and enrichment. Release built. Browser timings remain unverified.

## 2026-12-22 · Main window

Added overview, library navigation, topic filters, flashcards, typed recall, seven-day statistics and settings. Debug passed 25/25 tests and Release built. Checked light and dark layouts with an isolated sample library. Opened the installed Debug app from the menu and verified all seven sidebar destinations through Accessibility. Session scoring is temporary. Full keyboard interaction and review persistence remain unverified.

## 2026-12-22 · FSRS-6

Added local scheduling, per-sense history, due and new queues, four ratings, interval previews and review totals. The 29 tests passed, including a ten-review comparison against py-fsrs 6.3.4, old-schema migration, duplicate submission rejection, deletion and disk reload. A temporary macOS UI harness revealed an answer and pressed Nhớ, producing one event with a ten-minute interval. The installed app reopened from Finder and displayed Ôn tập after migrating both existing senses without adding review events. The menu extra was not available through Accessibility during the first launch check. Multi-device sync and physical keyboard shortcuts remain unverified.

## 2026-12-22 · swift-fsrs migration

Replaced the custom memory formulas with swift-fsrs 6.0.0. A temporary comparison walked every rating path through six on-time reviews starting one second before UTC midnight. All 5,460 transitions matched the old due dates, phases and counts. Maximum absolute stability difference was 0.000507 days and difficulty difference was below 0.00000004. Debug passed 31 tests and Release built with the locked dependency. An isolated UI smoke test previewed ten minutes for Nhớ and recorded one rating. Reopening the installed app kept the two existing meanings and zero ratings. Legacy progress compatibility was verified with a serialized fixture.

## 2026-12-22 · Contextual fill-in review

Debug passed 35 tests and Release built. A temporary macOS library used the supplied jellyfish sentence to verify the masked prompt, correct and incorrect responses, one explicit FSRS rating and fallback for a missing sentence. Checking an incorrect answer without rating recorded zero events. Opened the installed app in Điền từ mode and confirmed the two saved meanings and zero review events remained unchanged. Live Study4 capture was outside this check.

## 2026-12-22 · Saved lookup and editing

38 tests passed and Release built. Verified two senses and a rating after opening a pre-edit test store. An isolated macOS panel displayed both meanings of mitigate for mitigated, opened the reviewed sense, saved a corrected gloss and retained its progress. The installed library exposed the edit button and retained three senses, three contexts and zero reviews. No edits were made to the user's vocabulary.

## 2026-12-22 · Daily goals and streaks

Debug passed 44 tests and Release built. Tests cover repeated ratings and multiple senses, stale submissions, restart, deletion, local midnight, daylight saving and streak gaps. Verified light and dark layouts, 5/10 progress, 5/5 completion, a six-day streak and the activity grid using an isolated test store. The installed app showed a target of ten with zero ratings and retained three senses and three contexts.

## 2026-12-23 · Private library sync

46 Debug tests passed and the default Release build succeeded. Temporary SwiftData stores exercised duplicate events, concurrent ratings, stale snapshots, restart and refresh after another connection rated and deleted a card. Xcode automatic provisioning rejected the configured Personal Team because it lacks iCloud and Push Notifications. No live import, export or two-Mac verification was performed. See README for the development signing and two-Mac checks.

## 2026-12-23 · CloudKit development signing

Registered the Mac mini with team TJXGBYQSW8 and matched its provisioning UDID against the embedded Mac development profile. Debug and Release signatures verified with the CloudKit container and development push entitlement. All 46 tests passed. The library remains opt-in. Live sync between two Macs is still unverified.

## 2026-12-23 · Private CloudKit round trip

48 local tests passed. The opt-in development run passed all 50 tests, including a private CloudKit zone write/read/delete and a SwiftData export, fresh-store import and verified deletion on the same Mac mini. Release built successfully. Independent matching saves were tested with distinct ratings, overlapping contexts, editing, favorites, reopening and deletion in a local fixture. The live test used synthetic data. Push delivery between two physical Macs, production schema deployment and a visual check of the new settings remain unverified.

## 2026-12-24 · Mac and iPhone CloudKit development check

Verified the registered Mac development profile, private container and push entitlements. Mac Debug and Release built. The first paired run timed out on Mac. After separating deletion timeouts and allowing more time for asynchronous transfers, 51 Mac and 38 physical iPhone tests passed. A synthetic entry exported from Mac, imported on iPhone, returned as a favorite to a fresh Mac store and was deleted from CloudKit. This checks development transfers, not passive push delivery or concurrent offline ratings. Personal sync preferences were left unchanged.
