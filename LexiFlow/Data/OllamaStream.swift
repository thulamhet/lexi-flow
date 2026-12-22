import Foundation

/// One chat response. Only a complete JSON string can be shown before the final object.
struct OllamaStream {
    private struct Chunk: Decodable {
        struct Message: Decodable { let content: String }
        let message: Message
        let done: Bool
    }
    private struct Meaning: Decodable { let meaningVI: String }

    private var content = Data()
    private var preview: String?
    private(set) var done = false
    private let decoder = JSONDecoder()

    mutating func append(_ line: String) throws -> String? {
        guard !done, let chunk = try? decoder.decode(Chunk.self, from: Data(line.utf8)) else {
            throw LookupFailure.invalid
        }
        done = chunk.done
        let start = content.count
        content.append(contentsOf: chunk.message.content.utf8)
        guard content.count <= 65536 else { throw LookupFailure.invalid }
        guard preview == nil, !done, start < 2048 else { return nil }

        // Decode prefixes at field boundaries. Commas inside strings fail decoding.
        for index in content[start...].indices where content[index] == 0x2c {
            var prefix = content.prefix(index)
            prefix.append(0x7d)
            guard let value = try? decoder.decode(Meaning.self, from: prefix).meaningVI,
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  value.count <= 500 else { continue }
            preview = value
            return value
        }
        return nil
    }

    func finish() throws -> Explanation {
        guard done else { throw LookupFailure.invalid }
        guard !content.allSatisfy({ [9, 10, 13, 32].contains($0) }) else { throw LookupFailure.empty }
        guard let result = try? decoder.decode(Explanation.self, from: content).validated(),
              preview == nil || preview == result.meaningVI else { throw LookupFailure.invalid }
        return result
    }
}
