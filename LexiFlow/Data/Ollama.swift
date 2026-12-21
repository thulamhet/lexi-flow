import Foundation

private final class LocalOnly: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct Ollama: Sendable {
    let id = "ollama"
    private let session = URLSession(configuration: .ephemeral, delegate: LocalOnly(), delegateQueue: nil)

    func request(_ path: String, body: Data? = nil) async throws -> Data {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:11434/api/")!.appendingPathComponent(path))
        request.timeoutInterval = body == nil ? 3 : 60
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        for attempt in 0...1 {
            try Task.checkCancellation()
            do {
                let (data, response) = try await session.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode
                if code == 503 && attempt == 0 {
                    try await Task.sleep(for: .milliseconds(300))
                    continue
                }
                guard code == 200 else { throw LookupFailure.unavailable }
                return data
            } catch let error as URLError {
                try Task.checkCancellation()
                if error.code == .networkConnectionLost && attempt == 0 { continue }
                throw error.code == .timedOut ? LookupFailure.timeout : LookupFailure.unavailable
            }
        }
        throw LookupFailure.unavailable
    }

    func models() async throws -> [String] {
        try Self.localModels(await request("tags"))
    }

    static func localModels(_ data: Data) throws -> [String] {
        struct Tags: Decodable {
            struct Model: Decodable { let name: String; let remote_model, remote_host: String? }
            let models: [Model]
        }
        return try JSONDecoder().decode(Tags.self, from: data).models.filter {
            $0.remote_model == nil && $0.remote_host == nil && !$0.name.lowercased().contains("cloud")
        }.map(\.name).sorted()
    }
}
