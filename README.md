# LexiFlow

Native Swift 6 menu bar assistant for macOS 14+. Phase 0 displays selected English text locally. Open LexiFlow.xcodeproj, run LexiFlow, then grant Accessibility from its menu. See Docs/CAPTURE_COMPATIBILITY.md.

Use the book icon in the menu bar. Select Enable Accessibility, authorize this build in System Settings, then select Check Permission. Double-click a word in TextEdit or a supported browser. Click elsewhere to dismiss. Disable automatic capture or exclude individual apps in the menu.

The committed project builds directly in Xcode. When adding files or changing project settings, update project.yml and run xcodegen generate. Test with:

```sh
xcodebuild test -scheme LexiFlow -destination 'platform=macOS'
```

Clipboard fallback is off on every launch. It posts Copy to the active process after an unsupported selection. Use only with disposable clipboard data. Copy may replace existing data and participate in Universal Clipboard. The pasteboard has no atomic compare-and-restore operation. Concurrent writes, timeouts and application switches may cause data loss. Avoid sensitive pages even in supported apps.
