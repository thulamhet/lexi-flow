# Capture compatibility
Pending manual verification on TextEdit, Safari, Chrome and Study4. Browser trees can lag behind clicks. Static text may lack AXSelectedText.

## Manual protocol
Use disposable test data. Record OS, browser version, success count, method shown in Debug and whether focus changed. No selected content in reports.

1. Deny, grant, then revoke Accessibility. Check the menu status. Confirm no panel when denied, disabled or excluded.
2. Double-click words in TextEdit and then plain HTML in Safari and Google Chrome. Verify panel text, keyboard focus and dismissal.
3. In a Study4 Reading exercise try ordinary and highlighted passage words with default browser settings, including the first click after loading. Repeat quickly across words and tabs. Reject stale results. Test both browsers separately. Inspect chrome://accessibility for diagnosis only.
4. Try a dummy password field. Neither panel nor simulated copy should occur.
5. Enable fallback for one session. Test unsupported AX selection with a disposable plain or rich clipboard, blocked copy, a competing copy and switching applications. Verify clipboard contents and note any loss.
6. Test full screen and corners on secondary displays above and left of the primary screen. Measure click-to-panel latency separately for AX and Copy.

All manual cases pending. No Google Chrome installation found locally. 360Chrome is a separate test target. A successful run on Study4 without extensions is required before closing Phase 0.

## Follow-up on Edge
Study4 exposed 14 levels of AX nodes. A direct AX capture check matched the selected 12 characters after increasing bounded traversal depth. Phase 1 tested double-click through rendered explanation on local HTML in Edge with bank in a loan and a river sentence. Study4 end-to-end translation, Safari and Chrome still need verification.

## 2026-12-22 · Edge sentence recovery

Edge reported zero characters on the web area even though AXSelectedTextRange and AXStringForRange worked. LexiFlow now prefers the focused web selection and searches for a supported range within 500 UTF-16 units on either side, checking that the selected text matches. Local HTML verification recovered “Please take into account the cost.” across inline formatting and “We sat on the bank of the river.” for the second, highlighted occurrence of bank. These checks did not use a live Study4 exercise. Clipboard-only selection still lacks context.

## 2026-12-23 · Edge 159 cold selection

On Edge 159.0.4402.72 the application rejected AXManualAccessibility and initially exposed AXScrollArea without a focused element. Requesting AXEnhancedUserInterface made the web area available after a delay. Verified a first double-click on a local loan sentence in a fresh browser profile. The patched app displayed “ngân hàng” for “bank” while the previous build running alongside it showed no panel. Verified the same translation in the rebuilt Xcode Debug app. No live Study4 exercise was checked. Focus changes and protected fields are covered by retry policy tests.
