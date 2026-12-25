# LexiFlow

Double-click English text on macOS 14+ to see an IELTS explanation in Vietnamese and hear the selection. The bundled English–Vietnamese dictionary works offline. Explanations and CEFR estimates can be wrong.

## Xcode targets

Open `LexiFlow.xcodeproj`. Choose `LexiFlow` for macOS or `LexiFlowiOS` with an iPhone Simulator for iOS 17 or later. The iPhone app supports browsing, searching, adding and editing meanings, favorites, deletion and optional private sync. Choose **Chỉ lưu trên iPhone** to try it without iCloud.

On the iPhone home screen, tap **Tra từ hoặc cụm từ tiếng Anh**, enter a word or phrase and tap **Tra từ**. Tap the speaker to hear the pronunciation or a Vietnamese meaning to save it. Dictionary lookup works offline. On supported devices running iOS 26 or later with Apple Intelligence available, you can also enter an example sentence and tap **Giải thích bằng AI** for an on-device explanation.

For automatic lookup in Safari, enable **Settings → Apps → Safari → Extensions → LexiFlow** (on iOS 17, go directly to **Settings → Safari**). In Safari's page menu, choose **LexiFlow** and grant access to the site you want to read. Reload the page if it was already open. Press and hold an English word or select a phrase of up to 150 characters in the main webpage. Tap **Nghe** for speech, **+** beside a meaning to save it, or **Đóng** to dismiss. Open LexiFlow to import saved meanings. The extension looks up selections locally and skips editable fields. It does not run in other apps, embedded frames or Safari's PDF viewer.

In Safari or another app, select English text and choose **Share → LexiFlow** (look under **More** if needed). Share the selection, not the page URL. Edit the phrase if needed, then tap a Vietnamese meaning to save it locally and choose **Xong**. The extension reads the offline dictionary bundled in the containing app. Opening LexiFlow imports queued meanings into the library, where the existing iCloud preference applies. Only the selected term and dictionary entry are queued, without the page URL or surrounding text.

Under **Cài đặt → Nhắc mỗi ngày**, enable local notifications and choose a time. The reminder repeats daily even when there are no due cards. It is off by default.

Add the **LexiFlow → Ôn tập** widget from the iPhone Home Screen. Tap it to open the review tab. For the Lock Screen, customize the area below the clock and select the rectangular LexiFlow widget. It shows up to two distinct English words with saved pronunciations and Vietnamese meanings. It changes pairs on the hour and half hour when at least three words are available. Long text may be shortened and iOS privacy settings can hide words while locked.

The app shares due dates, the new card count and up to 48 distinct words with pronunciations and short meanings through the local App Group, prioritizing due cards and then new ones. Open the app to pick up library changes from iCloud. WidgetKit controls when updates appear. For device signing, the iOS app, widget, Safari extension and share extension need the App Group `group.com.nguyencongthu.lexiflow.ios`.

See [project layout](Docs/ARCHITECTURE.md#project-layout) for source and test membership. Run `xcodegen generate` when changing the file layout.

## Main window

Open the book menu → **Mở LexiFlow** for the overview or **Thư viện từ vựng** for direct access. If the menu icon is hidden, open the running app again from Finder to show the overview. Click a recent meaning or an IELTS topic to browse the library. **Luyện tập** checks typed English against the saved lemma. Each practice session samples up to ten saved meanings and leaves the review schedule unchanged.

## Daily learning and mistake notebook

On iPhone open **Trang chủ**, or on Mac open **Tổng quan**. **Kế hoạch hôm nay** shows due reviews, new words, multiple-choice questions, writing and mistake retries when available. Tap an unfinished task or choose **Tiếp tục học**. Both review tasks open the existing FSRS queue, with due cards first. The plan counts previously studied cards once per day, even if FSRS schedules another repetition. A quiz choice counts as one question. Writing and retries count distinct meanings attempted that day, regardless of correctness.

In **Cài đặt**, choose a new-word goal and practice targets. Defaults are 10 new words, 10 quiz answers, 5 written responses and 3 mistake retries. Set a practice target to zero to hide it. Targets stay on each device and are capped by available cards. Progress is recalculated from stored events using the local calendar. When private iCloud sync is enabled on both devices, imported history contributes to the current plan. An unfinished screen or quiz round does not transfer.

Open **Sổ tay lỗi sai** for unresolved or resolved meanings, the last seven days of errors, frequent quiz confusions and the ten most frequently missed meanings. Expanding a repeated error shows previous responses. **Luyện lại lỗi sai** asks you to type the English word from its Vietnamese meaning. A meaning is resolved after three successful sessions in a row. A new error reopens it. Each quiz, writing or retry round is a session. Regular flashcard and cloze successes count at most once per day. An incorrect cloze followed by **Quên** counts as one error. Earlier **Quên** ratings are included, but practice answers from before this version cannot be recovered.

## Daily goal and streak

Open **Cài đặt → Mục tiêu hằng ngày** or click the progress ring on **Tổng quan**. This Mac starts with a goal of 10 new words per day, adjustable from 1 to 100. The first FSRS rating for a word counts once across its meanings. Saving a word, revealing an answer or doing typing practice does not add new-word progress. You can continue past the goal.

Any FSRS rating keeps your streak going, including Quên and reviews of older words. Yesterday's streak remains active until the end of today. Missing a whole local day resets it. **Thống kê** shows the current and longest streaks. Hover over a day in the 20-week calendar to see ratings and new words. The seven-day bar chart counts words saved.

Activity is calculated from review history still in the library. Deleting a meaning also deletes its ratings and may change past totals or streaks. Dates follow the Mac's current time zone.

## Collocations

Choose **Ôn tập → Cụm từ** on iPhone or Mac, or **Luyện tập → Cụm từ** on Mac. **Mẫu** contains 25 offline phrases with Vietnamese glosses and example sentences. Tap the speaker to listen or **Lưu cụm từ** to add a phrase and its sentence to the normal review library.

**Của tôi** combines saved multi-word entries with collocations from saved explanations. To add your own, edit a meaning in the library and enter one phrase per line under **Cụm từ thường dùng**. Saving a meaning through the offline dictionary alone does not generate new collocations.

**Chọn động từ** uses four options for phrases with prepared verb exercises. **Điền cả cụm** asks for the complete saved phrase, with an initial-letter pattern and a context sentence when available. Each round has up to ten questions. Review the answers or retry missed items at the end. Round results are temporary and do not change FSRS ratings or the mistake notebook.

## Multiple-choice practice

Open **Ôn tập → Trắc nghiệm** on iPhone or Mac. On Mac, quizzes are also available under **Luyện tập**. Pick English to Vietnamese or Vietnamese to English. Each round uses up to ten prompts from your library, prioritizing cards in relearning, due cards and high FSRS difficulty. Each question needs three distinct incorrect options. LexiFlow excludes other saved answers for the same prompt, so a small library may need more words before a round is available.

Check the correct answer after each choice and review missed prompts at the end. The score is shown for the current round. Each answer contributes to daily quiz progress and the mistake notebook. Quiz answers do not change FSRS scheduling or streaks.

## Spaced repetition

Xcode resolves [swift-fsrs 6.0.0](https://github.com/open-spaced-repetition/swift-fsrs/tree/v6.0.0) through Swift Package Manager. First builds need network access unless the package is cached. Reviews run offline. The app bundles the [MIT license](Shared/Resources/SwiftFSRSLicense.txt).

Choose **Ôn tập**. Due meanings appear before new meanings. **Điền từ** initially hides the selected word or phrase in its saved source sentence. Type the original form and press Return to check it, or choose **Xem đáp án**. Repeated blanks take the same answer. Matching ignores case, extra whitespace and straight versus curly apostrophes. If a suitable source sentence is missing, LexiFlow shows a flashcard. Select **Thẻ từ** for flashcards only. The app remembers your choice on this Mac.

Checking or revealing an answer leaves the schedule unchanged. Rate recall with 1 (Quên), 2 (Khó), 3 (Nhớ) or 4 (Dễ). Use Khó for a correct but difficult recall and Quên if you needed the answer. Each button previews the next interval. For a new card the defaults are 1 minute, 5 minutes 30 seconds, 10 minutes and 8 days respectively. A card returns automatically when due while the workspace is open.

Open **Từ vựng** and select a reviewed meaning to inspect its next due date and expand **Lịch sử**. **Thống kê** counts reviews for meanings still in the library. Deleting a meaning removes its history. Schedules and events persist locally. Earlier manual sessions had no saved ratings and start as new cards.

## Offline dictionary

Use the book menu → **Chỉ tra từ điển · Không dùng AI** for fully offline lookup without installing Ollama. Choose the bookmark beside a meaning to save immediately. With AI enabled, dictionary results appear first and model details arrive later. For multiple meanings the labeled AI suggestion can differ from the dictionary. Missing words fall back to the selected model only when AI is enabled. Use **Lưu từ** to save the full explanation after checking it.

Dictionary data from [Thích Học](https://github.com/thichhoc-org/thichhoc-dict/tree/4d6e92e8bcf8e3e762410c2b0a9f98fea8e62e5b), adapted to SQLite under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). See [credits](Shared/Resources/DictionaryCredits.txt), the menu or look up thichhoc. To rebuild, check out the linked revision and run `python3 Tools/build_dictionary.py /path/to/thichhoc-dict` from the LexiFlow root.

## Choose a provider

On macOS 26+ with Apple Intelligence enabled and Vietnamese support, choose AI → Apple Intelligence from the menu bar. This mode works without installing Ollama. The choice persists locally. For Ollama, choose a downloaded model from AI. LexiFlow never automatically switches between providers on a failed lookup.

## Run locally

1. Install Ollama. On a Mac with Homebrew run `brew install ollama`, then `brew services start ollama`. This starts a login service. To run only in a terminal use `ollama serve` instead.
2. Run `ollama pull qwen3:4b` (about 2.5 GB). Use a local chat model supporting structured JSON. To switch, use the book menu → AI → Làm mới danh sách mô hình.
3. Open LexiFlow.xcodeproj in Xcode. Select your Apple Development team for local builds. Run LexiFlow, open the book icon in the menu bar, choose Enable Accessibility and authorize this build in System Settings. Choose Check Permission.
4. Try “The bank approved her loan.” and “We sat on the river bank.” in TextEdit or a browser. Double-click bank. Check the sentence in the panel. Click the speaker to hear the selection or click elsewhere to dismiss.

Automatic capture applies to Edge, Chrome, Safari, TextEdit, Preview and 360Chrome. Disable it or exclude apps in the menu. Context depends on the source. Without a reliable sentence, the panel indicates that it uses the common meaning. A cold model may take longer to answer.

## Privacy

Practice history includes the selected or typed answer, expected answer, result, session identifier, date and related meaning. SwiftData stores these locally and includes them in private iCloud sync when enabled. Deleting the meaning removes its practice history. The new CloudKit schema includes PracticeRecord and the optional ReviewRecord.linkedAttempt field. Verify these changes in the development container before deploying the schema to production.

The Ollama provider sends the selection and optional sentence to Ollama on 127.0.0.1. Apple Intelligence uses the on-device system model. Use a trusted local server and local models. It skips cloud tags and HTTP redirects. Up to 100 successful lookups are cached in RAM until eviction or quit. Avoid sensitive pages. Clipboard fallback is off on every launch. It simulates Copy and can affect Universal Clipboard. Restoration is best effort. Concurrent changes, app switches and timeouts can cause clipboard data loss.

## Development

The committed project builds directly. When adding files or changing project settings update project.yml and run `xcodegen generate`. Use `xcodebuild test -scheme LexiFlow -destination 'platform=macOS'` for offline tests.

Run the optional local evaluation from the repository root with a running Ollama instance.

```sh
swiftc -swift-version 6 Shared/Domain/Models/Vocabulary.swift macOS/Data/AI/Ollama.swift macOS/Data/AI/OllamaStream.swift Shared/Data/AI/AppleVocabulary.swift Tools/Evaluate.swift -o /tmp/lexiflow-evaluate
/tmp/lexiflow-evaluate "Apple Intelligence"
/tmp/lexiflow-evaluate qwen3:4b
```

Review results manually against Docs/EVALUATION.json. Keyword matches are a rough check and do not measure translation accuracy.

The panel shows the Vietnamese meaning as soon as that field arrives. You can dismiss it before the rest finishes. Only completed results are cached. LexiFlow asks Ollama to keep the model loaded for 15 minutes after use to reduce reload delays. The first lookup after an idle period can take longer. The evaluation tool reports preview and completion times separately.

## Look up a phrase

Select a phrase by dragging, then hold Option (⌥) as you release the mouse. Ordinary highlighting stays silent. The menu toggle “Double-click & ⌥ Drag” controls both gestures. Phrase lookup only uses Accessibility and never simulates Copy. A selection spanning formatted text may lack a source sentence.

## Saved vocabulary

After the full explanation appears, choose **Lưu từ**. The book menu opens **Thư viện từ vựng**. Search by word, selected form, meaning, definition or topic. Sort by newest or A–Z. Stars apply to all meanings of a lemma. Deleting a meaning removes its saved sources after confirmation.

Lookups show **Đã lưu** when the selected text or a resolved dictionary lemma matches saved vocabulary. Click a saved meaning to see its sources and review history in the library. Dictionary inflection coverage varies by word. The bookmark remains available for adding another source or saving a different meaning.

Select a meaning in **Từ vựng** and click the pencil or press ⌘E. Edit the Vietnamese gloss, English definition, example, translation or comma-separated IELTS topics. Choose **Lưu thay đổi**. The same sense keeps its source contexts and FSRS history. Changing the gloss changes its duplicate key. Saving the old gloss again creates a separate sense.

Saved explanations, selection, source app identifier, optional sentence and timestamp persist locally in SwiftData. Private iCloud sync is optional on supported builds. Source URLs are not captured. Check AI output before saving.

## Private iCloud sync (development)

Sync is off by default. Debug and Release builds use automatic development signing with team `TJXGBYQSW8` and `LexiFlow.entitlements`. The app ID needs iCloud and Push Notifications, with the container `iCloud.com.nguyencongthu.lexiflow` attached. For a local-only build with a Personal Team, override `DEVELOPMENT_TEAM` and clear `CODE_SIGN_ENTITLEMENTS`. If the team uses a different container, update both the entitlement and LibrarySync.identifier. Use the development CloudKit environment on both Macs.

In **Cài đặt → iCloud**, enable sync and quit and reopen LexiFlow. The existing library, including saved source text, application identifiers, favorites and ratings, can then upload to the private database. Deletions propagate. Daily targets stay on each device. Turning sync off takes effect after relaunch and does not erase the cloud copy. Use **Kiểm tra tài khoản** to check whether iCloud is available. This button does not force a transfer. Settings shows current operations, transfer errors and the most recent successful import and export observed by this installation. A successful operation can cover an empty batch. To verify a specific change, look for it on the other Mac.

Matching normalized lemmas, parts of speech and Vietnamese glosses share one card. Distinct contexts and rating events from both devices contribute to it. Editing or deleting that card affects all matching copies currently present. Other meanings stay separate.

The normal test suite uses local stores. To run the two additional live checks, sign in to a development test account and run the following command. These tests create and remove a disposable private zone and a synthetic SwiftData entry. Temporary stores can download existing records from the development container. The tests never open the regular library. A network interruption can delay cleanup.

```sh
xcodebuild -scheme LexiFlow -destination platform=macOS 'OTHER_SWIFT_FLAGS=$(inherited) -D CLOUDKIT_LIVE_TEST' test
```

For a two-Mac check, use isolated accounts with the same test Apple ID. Save a synthetic word with a sentence on A. Wait for it on B, edit the meaning and mark it as a favorite on B, then verify A. Disconnect both Macs, rate the same due card once on each, reconnect and compare history, next due date and activity after reopening both apps. Expect two ratings and one new word on the first rating day. Delete the test sense on A and verify removal on B.
