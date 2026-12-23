# Roadmap
0. Verify Study4 selection and panel.
1. Contextual Ollama lookup.
2. SwiftData library and private CloudKit.
3. FSRS and pronunciation.
4. IELTS practice.
5. Distribution and refinement.

Phase 1 implemented. See PROGRESS.md for measured local inference results and remaining browser checks.

Phase 2 local saves, browsing, saved-sense recognition and editing implemented. Opt-in private CloudKit integration is implemented. Verified live development export, fresh-store import and deletion on one Mac. Independent matching saves share one logical card. Two-device push verification remains open.

Phase 3 includes local swift-fsrs scheduling, per-sense events, review history, daily goals, streaks and a 20-week activity calendar. Next, validate event import and replay with private CloudKit on two Macs. Daily reminders remain optional.

Phase 4 includes offline fill-in review from saved source sentences. Generated exercises and writing feedback remain open.

## iPhone study flow

Trang chủ shows the daily new-word goal, streak and due and fresh counts. Ôn tập prioritizes due senses before new cards. Điền từ uses saved source sentences when possible and falls back to recognition. Only an explicit rating changes the schedule. Thống kê shows seven days of reviews and both streaks. The goal in Cài đặt is local to the device.

Verified 27 tests and a Release build on iPhone 17e Simulator. The integration test covers a manual entry, a masked sentence, rating, persisted due date and daily activity after reopening. Audible playback and live cross-device rating imports still need verification.
