import ExtensionKit
import SwiftUI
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
        }
        .id(selection)
    }
}
