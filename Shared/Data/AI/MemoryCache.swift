actor MemoryCache: VocabularyCache {
    private var entries = [LookupKey: Explanation]()
    private var order = [LookupKey]()
    func get(_ key: LookupKey) -> Explanation? { entries[key] }
    func put(_ value: Explanation, for key: LookupKey) {
        if entries.updateValue(value, forKey: key) == nil { order.append(key) }
        if order.count > 100 { entries.removeValue(forKey: order.removeFirst()) }
    }
}
