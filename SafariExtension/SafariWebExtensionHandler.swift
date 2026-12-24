import SafariServices

final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let item = context.inputItems.first as? NSExtensionItem
        guard let message = item?.userInfo?[SFExtensionMessageKey] as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: message),
              let request = try? JSONDecoder().decode(SafariLookup.self, from: data) else {
            context.cancelRequest(withError: LookupFailure.invalid)
            return
        }
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        let dictionary = SQLiteDictionary(url: app.appendingPathComponent("Dictionary.sqlite"))
        let reply = SafariReply(context: context)
        Task {
            do {
                let entries = try await request.run(dictionary: dictionary)
                let encoded = try JSONEncoder().encode(entries)
                reply.send(["entries": try JSONSerialization.jsonObject(with: encoded)])
            } catch {
                reply.send(["error": true])
            }
        }
    }
}

private struct SafariReply: @unchecked Sendable {
    let context: NSExtensionContext

    func send(_ message: [String: Any]) {
        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: message]
        context.completeRequest(returningItems: [response])
    }
}
