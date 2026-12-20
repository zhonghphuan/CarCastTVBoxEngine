import Foundation
import YingxiaQuickJS

public enum TVBoxJavaScriptOperation: Sendable {
    case home
    case search(keyword: String)
    case detail(ids: [String])
    case playback(flag: String, id: String)

    fileprivate var method: String {
        switch self {
        case .home: "homeContent"
        case .search: "searchContent"
        case .detail: "detailContent"
        case .playback: "playerContent"
        }
    }

    fileprivate var arguments: [Any] {
        switch self {
        case .home: [false]
        case let .search(keyword): [keyword, false, "1"]
        case let .detail(ids): [ids]
        case let .playback(flag, id): [flag, id, [String]()]
        }
    }
}

public enum TVBoxJavaScriptError: Error, Sendable {
    case unavailable
    case invalidInput
    case invalidResponse
    case scriptFailed(String)
}

/// Runs a supplied CatVod-style ES module on a single thread. The module receives only its
/// arguments and the JavaScript standard library. The host provides no I/O or external modules.
public enum TVBoxJavaScript {
    public static func response(
        from source: String,
        to operation: TVBoxJavaScriptOperation,
        extensionValue: String = ""
    ) throws -> Data {
        guard !source.utf8.contains(0), source.utf8.count <= 2 * 1024 * 1024 else {
            throw TVBoxJavaScriptError.invalidInput
        }
        return try source.withCString { sourceBytes in
            // The VM and callback are synchronous, so the source pointer remains alive until free.
            let opaque = UnsafeMutableRawPointer(mutating: sourceBytes)
            guard let script = tv_script_create(opaque, host, 32 * 1024 * 1024, 512 * 1024) else {
                throw TVBoxJavaScriptError.unavailable
            }
            defer { tv_script_free(script) }
            if let error = tv_script_module(script, "carcast:runner", bootstrap, 1) {
                defer { free(error) }
                throw TVBoxJavaScriptError.scriptFailed(String(cString: error))
            }
            let inputs = try JSONSerialization.data(withJSONObject: [operation.method, operation.arguments, extensionValue])
            let expression = "globalThis.carCastCall(...\(String(decoding: inputs, as: UTF8.self)))"
            guard let output = tv_script_call(script, expression, 2) else { throw TVBoxJavaScriptError.invalidResponse }
            defer { free(output) }
            let envelope = try JSONSerialization.jsonObject(with: Data(String(cString: output).utf8)) as? [String: Any]
            if let error = envelope?["error"] as? String { throw TVBoxJavaScriptError.scriptFailed(error) }
            if let json = envelope?["value"] as? String { return Data(json.utf8) }
            guard let object = envelope?["value"], JSONSerialization.isValidJSONObject(object) else {
                throw TVBoxJavaScriptError.invalidResponse
            }
            return try JSONSerialization.data(withJSONObject: object)
        }
    }

    private static let host: TVScriptHost = { source, operation, argument in
        guard let source, let operation, let argument else { return nil }
        let request = String(cString: argument)
        switch String(cString: operation) {
        case "resolve" where request == "carcast:runner\ncarcast:spider":
            return strdup("carcast:spider")
        case "module" where request == "carcast:spider":
            return strdup(source.assumingMemoryBound(to: CChar.self))
        default:
            return nil
        }
    }

    private static let bootstrap = """
    import spider from 'carcast:spider';
    globalThis.carCastCall = async (method, args, extension) => {
        if (typeof spider.init === 'function') await spider.init(extension);
        if (typeof spider[method] !== 'function') throw new Error('Missing spider method: ' + method);
        return spider[method](...args);
    };
    """
}
