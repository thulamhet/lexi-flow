import ExtensionKit
import SwiftUI
import WidgetKit
import TranslationUIProvider

@main
final class LexiFlowTranslationProvider: @preconcurrency TranslationUIProviderExtension {
    @MainActor var body: some TranslationUIProviderExtensionScene {
        TranslationUIProviderSelectedTextScene { context in
            SelectedTextLookup(context: context)
        }
    }
}

private struct SelectedTextLookup: View {
    @State var context: TranslationUIProviderContext

    var body: some View {
        let selection = String((context.inputText ?? "").characters)
        ShareLookupView(text: selection, embedded: true) {
            context.finish(translation: nil)
        } extra: { term, entries in
            let request = CapturedText(text: term, source: "LexiFlow Translate", method: .manual)
            AppleExplanationView(request: request, entries: entries, expand: { context.expandSheet() }, save: { explanation in
                try await ExtensionVocabulary.shared.save(explanation, selection: request)
                if RecentLookups.record(.init(lemma: explanation.lemma, meaning: explanation.meaningVI, phonetic: explanation.phonetic)) {
                    WidgetCenter.shared.reloadTimelines(ofKind: ReviewSnapshot.kind)
                }
                context.finish(translation: nil)
            })
        }
        .id(selection)
    }
}
