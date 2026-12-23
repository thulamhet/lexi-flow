# Architecture

## Project layout

One Xcode project builds two applications. XcodeGen reads directory membership from `project.yml`. Run `xcodegen generate` after adding, moving or removing files and review the generated diff before committing.

| Directory | Responsibility |
| --- | --- |
| Shared/Domain | Models, repository protocols and use cases for both apps |
| Shared/Data | SwiftData records and repository, SQLite reader and AI cache |
| Shared/Services | CloudKit status and events, FSRS adapter and speech |
| Shared/ViewModels | Library and lookup state |
| macOS | Menu bar app, workspace features, capture integration and local AI providers |
| iOS | App lifecycle, onboarding, library, iCloud settings, reusable views and design system |
| Tests | Shared fixtures and platform-specific suites |

The Mac scheme is `LexiFlow`. Its entry point is `macOS/App/LexiFlowApp.swift`. The iPhone scheme is `LexiFlowiOS`. Its entry point is `iOS/App/LexiFlowiOSApp.swift`. Select an iPhone Simulator for mobile development. Both targets compile the same SwiftData model declarations and CloudKit settings. The bundled dictionary database and its attribution remain in the Mac target.

On iPhone, OnboardingView records the storage preference before the app constructs LibraryObserver. LibraryView owns the search query, filters and navigation path. WordDetailView resolves the selected UUID against refreshed library items. WordFormView delegates manual saves to the iOS LibraryViewModel extension in ManualEntry.swift. Shared repository logic handles deduplication and scheduling.

AppContainer wires a main actor coordinator and SwiftUI panel to a Foundation capture use case. SystemIntegration owns global mouse monitoring, serialized AX IPC and optional clipboard access. Only values cross isolation boundaries.

## Phase 1

AppContainer injects an Ollama provider and a bounded actor cache into LookupVocabulary. AppCoordinator owns the current capture task and checks the application and request ID after asynchronous work. LookupViewModel converts service failures to panel states. The panel owns the speech synthesizer. The cache key includes the entire request, provider, model and prompt revision.

The AX worker requests a bounded range around the selection when supported. The fallback isolates a sentence from the hit static text element only when the selection is unambiguous. Clipboard capture supplies no context. No page URL, application identifier or clipboard snapshot goes to Ollama.

## Progressive display

A single local chat request streams newline-delimited JSON. The ordered schema places meaningVI first. OllamaStream decodes a complete field at a JSON boundary before notifying the UI. The coordinator checks focus and the request ID for previews and final updates. Only a complete validated explanation enters the memory cache. A provider that sends the meaning last still displays the final result. Partial streams and cancellation do not create cache hits.

## Local library

AppContainer injects LocalVocabulary through LibraryViewModel. A dedicated actor opens SwiftData lazily and uses one context per operation. EntryRecord, SenseRecord and ContextRecord reference parent UUIDs. Explicit saves match lemma, part of speech and Vietnamese gloss after normalization. Repeated selections with the same sentence and app are ignored. A different source adds a context. The first explanation is retained. The library loads into memory for search on opening.

## Offline dictionary

SQLiteDictionary opens the bundled file read-only on its actor. The forms primary key indexes normalized surface forms, ranking exact matches before inflections. A dictionary card can be saved before inference. A later explicit save of the same lemma, part and meaning can fill in the AI details. The SwiftData store stays separate. The provider cache includes the optional dictionary hints. The standalone model evaluation tool measures providers without dictionary hints.

## Workspace

AppCoordinator retains one NSWindow hosting WorkspaceView. The menu and settings share LookupOptions. The overview, topic filters, library and seven-day chart read the same LibraryViewModel. StudySession holds a temporary snapshot of senses for typed recall. No practice results are written to SwiftData.

## Scheduled reviews

GetDueReviews orders due senses by deadline and separates unseen senses. WorkspaceView sleeps until the next deadline and refreshes its clock on activation. DailyReviewView pins the prompt while the learner answers. SubmitReview sends the expected review count to LocalVocabulary. This actor checks the deadline and count, inserts a ReviewRecord, updates the ProgressRecord snapshot and saves both in one SwiftData context. A new or previously unreviewed sense has no snapshot.

The scheduler accepts explicit dates. ReviewRecord stores fractional scheduled days to retain minute steps. ReviewScheduler.reconcile can rebuild states by sorting immutable events by timestamp and UUID and ignoring repeated event IDs. SwiftData mirrors the named store into the private CloudKit database when enabled. Once sync has been enabled, reads replay events for each logical sense instead of trusting competing snapshots. The app delegate observes Core Data mirroring events. CloudSyncStatus tracks active operations and remembers successful import and export times separately. A completed import invalidates cached activity and refreshes the library. Account changes clear the displayed transfer history.

SwiftFSRSScheduler is the only adapter that imports FSRS. The repository exposes its scheduler through the domain contract so previews and writes use the same configuration. Card conversion is transient. Stored ReviewState and ReviewEvent values retain their original formats. Existing due dates remain untouched until a rating is submitted.

ClozeExercise searches saved contexts in repository order for a sentence containing the selected surface form as a whole word or phrase. It masks every matching occurrence and skips prompts with no remaining letters. DailyReviewView uses the same sense queue and rating action in both modes. Typed responses stay in view state and are discarded when the card or mode changes.

## Saved lookup and editing

LookupView runs a cancellable task keyed by selected form, resolved lemmas and library revision. LocalVocabulary fetches matching entries, senses and progress without loading source contexts. Clicking a saved row opens a fresh library view focused on its UUID. SenseEdit applies validated fields to the current payload inside the repository actor.

## Daily activity

LocalVocabulary projects entry and sense IDs, then enumerates rating dates and sense IDs in batches of 500. StudyActivity retains per-day counts and the earliest local day per entry. LibraryViewModel updates that summary only after successful rating writes and rebuilds it on deletion or time zone changes. The workspace observes calendar day changes and app activation without polling. The dailyNewWordTarget preference lives in local AppStorage.
