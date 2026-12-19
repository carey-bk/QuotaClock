import Foundation

/// Codex downloads its list of models, 600 KB, whenever it starts with a login, and every quota read is such a start.
/// Reading quotas needs no models, and a Codex that is handed a list of its own downloads none.
struct CodexModelList: Sendable {
    let file: URL

    /// Hands the list to the next start. There is none before the first download.
    var arguments: [String] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        return ["-c", "model_catalog_json=\"" + file.path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""]
    }
    /// One model out of what was just downloaded will do.
    func keep(from home: URL) {
        let download = home.appendingPathComponent("models_cache.json")
        guard !FileManager.default.fileExists(atPath: file.path),
              let size = try? download.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 16_777_216, let data = try? Data(contentsOf: download),
              let models = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["models"] as? [[String: Any]],
              let smallest = models.compactMap({ try? JSONSerialization.data(withJSONObject: ["models": [$0]]) }).min(by: { $0.count < $1.count }) else { return }
        try? CodexSwitchTransaction.writePrivate(smallest, to: file)
    }
    func forget() { try? FileManager.default.removeItem(at: file) }
}
