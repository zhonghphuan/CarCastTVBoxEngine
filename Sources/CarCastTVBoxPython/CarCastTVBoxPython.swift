import CarCastTVBoxEngine
import CarCastTVBoxPythonBridge
import Foundation

public enum TVBoxPythonError: Error, Sendable {
    case unavailable
    case invalidInput
    case invalidResponse
    case scriptFailed(String)
}

/// Runs code that the caller has already reviewed and authorized. CPython runs with the
/// application's privileges. This API does not isolate untrusted Python code.
public enum TVBoxPython {
    private static let queue = DispatchQueue(label: "com.drivecast.tvbox.python", qos: .userInitiated)

    public static var isAvailable: Bool {
        bundlePaths() != nil
    }

    public static func response(
        fromTrustedSource source: String,
        to operation: TVBoxScriptOperation,
        extensionValue: String = ""
    ) async throws -> Data {
        try Task.checkCancellation()
        guard let paths = bundlePaths() else { throw TVBoxPythonError.unavailable }
        guard !source.utf8.contains(0), source.utf8.count <= 2 * 1024 * 1024 else {
            throw TVBoxPythonError.invalidInput
        }
        let request = try JSONSerialization.data(withJSONObject: [
            "source": source, "method": operation.pythonMethod,
            "args": operation.pythonArguments, "extension": extensionValue
        ])
        let text = String(decoding: request, as: UTF8.self)
        let response: Data = try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result {
                    guard let reply = CarCastTVBoxPythonRequest(paths.framework, paths.home, paths.host, text) else {
                        throw TVBoxPythonError.invalidResponse
                    }
                    defer { free(reply) }
                    let envelope = Data(String(cString: reply).utf8)
                    guard let object = try JSONSerialization.jsonObject(with: envelope) as? [String: Any] else {
                        throw TVBoxPythonError.invalidResponse
                    }
                    if let error = object["error"] as? String {
                        throw TVBoxPythonError.scriptFailed(error)
                    }
                    if let json = object["result"] as? String { return Data(json.utf8) }
                    throw TVBoxPythonError.invalidResponse
                })
            }
        }
        try Task.checkCancellation()
        return response
    }

    private static func bundlePaths() -> (framework: String, home: String, host: String)? {
        guard let frameworks = Bundle.main.privateFrameworksURL,
              let resources = Bundle.main.resourceURL,
              let host = Bundle.module.url(forResource: "Runtime", withExtension: nil) else { return nil }
        let framework = frameworks.appendingPathComponent("Python.framework/Python")
        let home = resources.appendingPathComponent("python")
        guard FileManager.default.fileExists(atPath: framework.path),
              FileManager.default.fileExists(atPath: home.appendingPathComponent("lib/python3.14/encodings").path) else { return nil }
        return (framework.path, home.path, host.path)
    }
}

private extension TVBoxScriptOperation {
    var pythonMethod: String {
        switch self {
        case .home: "homeContent"
        case .search: "searchContent"
        case .detail: "detailContent"
        case .playback: "playerContent"
        }
    }

    var pythonArguments: [Any] {
        switch self {
        // The home view only needs recommendations, not each category's filters.
        case .home: [false]
        case let .search(keyword): [keyword, false, "1"]
        case let .detail(ids): [ids]
        case let .playback(flag, id): [flag, id, [String]()]
        }
    }
}
