import Foundation

// Run from the repo root. Only the committed synthetic examples are used.
@main struct Evaluate {
    struct Sample: Decodable {
        let word, sentence: String
        let expected: [String]
    }

    static func main() async throws {
        let model = CommandLine.arguments.dropFirst().first ?? "qwen3:4b"
        let provider: any VocabularyProvider = model == AppleVocabulary.name ? AppleVocabulary() : Ollama()
        guard (try? await provider.models())?.contains(model) == true else {
            print("Unavailable", model)
            return
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: "Docs/EVALUATION.json"))
        let samples = try JSONDecoder().decode([Sample].self, from: data)
        var valid = 0
        var matches = 0
        for sample in samples {
            let start = ContinuousClock.now
            do {
                let result = try await provider.explain(.init(selectedText: sample.word, context: sample.sentence), model: model) { _ in
                    print("Preview", sample.word, start.duration(to: .now))
                }
                valid += 1
                let match = sample.expected.contains { result.meaningVI.localizedCaseInsensitiveContains($0) }
                if match { matches += 1 }
                print(sample.word, result.meaningVI, result.phonetic, match ? "match" : "review", start.duration(to: .now))
            } catch {
                print(sample.word, "failed", type(of: error))
            }
        }
        print("Valid", valid, "of", samples.count, "keyword matches", matches)
    }
}
