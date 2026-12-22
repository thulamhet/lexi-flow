import SwiftUI

@MainActor @Observable final class LookupViewModel {
    enum State {
        case loading, meaning(String), ready(Explanation), empty, failed(String)
    }
    private let lookup: LookupVocabulary
    private let apple: LookupVocabulary
    let appleName: String
    private let availability: () -> String?
    var appleStatus: String?
    var useApple = UserDefaults.standard.bool(forKey: "useAppleIntelligence") {
        didSet { UserDefaults.standard.set(useApple, forKey: "useAppleIntelligence") }
    }
    var model = UserDefaults.standard.string(forKey: "localModel") ?? "qwen3:4b" {
        didSet { UserDefaults.standard.set(model, forKey: "localModel") }
    }
    var available = [String]()
    var status = "Check Ollama"
    init(lookup: LookupVocabulary, apple: LookupVocabulary, appleName: String, availability: @escaping () -> String?) {
        self.appleName = appleName
        self.availability = availability
        self.lookup = lookup
        self.apple = apple
        appleStatus = availability()
    }

    func refresh() async {
        appleStatus = availability()
        status = "Checking…"
        do {
            available = try await lookup.provider.models()
            status = available.isEmpty ? "No local models" : "Ollama online"
        } catch {
            available = []
            status = "Ollama offline"
        }
    }

    func resolve(_ item: CapturedText, preview: MeaningPreview) async -> State {
        do {
            let input = LookupInput(selectedText: item.text, context: item.sentence)
            if useApple {
                if let reason = availability() { return .failed(reason) }
                return .ready(try await apple(input, model: appleName, preview: preview))
            }
            return .ready(try await lookup(input, model: model, preview: preview))
        } catch LookupFailure.empty { return .empty }
        catch LookupFailure.missingModel { return .failed("Chọn model đã tải trong menu LexiFlow → AI.") }
        catch LookupFailure.invalid { return .failed("Phản hồi không đúng định dạng. Hãy thử lại hoặc đổi model.") }
        catch LookupFailure.timeout { return .failed("Model phản hồi quá chậm. Hãy thử lại.") }
        catch {
            return .failed(useApple ? "Apple Intelligence chưa trả được kết quả. Thử lại hoặc chọn Ollama trong menu AI."
                           : "Không kết nối được với model. Kiểm tra Ollama trong menu LexiFlow.")
        }
    }
}
