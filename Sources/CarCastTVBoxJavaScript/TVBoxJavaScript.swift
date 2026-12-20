import CarCastTVBoxEngine
import Foundation
import YingxiaQuickJS

public typealias TVBoxJavaScriptOperation = TVBoxScriptOperation

private extension TVBoxScriptOperation {
    fileprivate var method: String {
        switch self {
        case .home: "home"
        case .search: "search"
        case .detail: "detail"
        case .playback: "play"
        }
    }

    fileprivate var arguments: [Any] {
        switch self {
        case .home: [true]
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

/// Runs CatVod-style ES modules in QuickJS. Network access is available only through
/// the supplied transport. Without a transport the module is self-contained.
public enum TVBoxJavaScript {
    public typealias Transport = (_ request: URLRequest, _ followsRedirects: Bool) throws -> (Data, HTTPURLResponse)

    public static func response(
        from source: String,
        to operation: TVBoxJavaScriptOperation,
        extensionValue: String = "",
        sourceKey: String = "",
        scriptURL: URL? = nil,
        transport: Transport? = nil
    ) throws -> Data {
        guard !source.utf8.contains(0), source.utf8.count <= 2 * 1024 * 1024 else {
            throw TVBoxJavaScriptError.invalidInput
        }
        let context = Unmanaged.passRetained(TVBoxJavaScriptHost(source: source, scriptURL: scriptURL, transport: transport))
        defer { context.release() }
        let opaque = context.toOpaque()
        guard let script = tv_script_create(opaque, host, 32 * 1024 * 1024, 512 * 1024) else {
            throw TVBoxJavaScriptError.unavailable
        }
        defer { tv_script_free(script) }
        let setupTimeout = transport == nil ? 1 : context.takeUnretainedValue().remainingTime
        if let error = tv_script_module(script, "carcast:runner", prelude, 1) {
            defer { free(error) }
            throw TVBoxJavaScriptError.scriptFailed(String(cString: error))
        }
        if let error = tv_script_module(script, "carcast:bootstrap", bootstrap, setupTimeout) {
            defer { free(error) }
            throw TVBoxJavaScriptError.scriptFailed(String(cString: error))
        }
        let inputs = try JSONSerialization.data(withJSONObject: [
            operation.method, operation.arguments, extensionValue, sourceKey
        ])
        let expression = "globalThis.carCastCall(...\(String(decoding: inputs, as: UTF8.self)))"
        let runTimeout = transport == nil ? 2 : context.takeUnretainedValue().remainingTime
        guard runTimeout > 0, let output = tv_script_call(script, expression, runTimeout) else {
            throw TVBoxJavaScriptError.invalidResponse
        }
        defer { free(output) }
        let envelope = try JSONSerialization.jsonObject(with: Data(String(cString: output).utf8)) as? [String: Any]
        if let error = envelope?["error"] as? String { throw TVBoxJavaScriptError.scriptFailed(error) }
        if let json = envelope?["value"] as? String { return Data(json.utf8) }
        guard let object = envelope?["value"], JSONSerialization.isValidJSONObject(object) else {
            throw TVBoxJavaScriptError.invalidResponse
        }
        return try JSONSerialization.data(withJSONObject: object)
    }

    private static let host: TVScriptHost = { context, operation, argument in
        guard let context, let operation, let argument else { return nil }
        let host = Unmanaged<TVBoxJavaScriptHost>.fromOpaque(context).takeUnretainedValue()
        guard let response = host.reply(to: String(cString: operation), argument: String(cString: argument)) else {
            return nil
        }
        return strdup(response)
    }

    private static let prelude = """
    const request = (address, options = {}) => {
        const reply = __host('http', JSON.stringify({ ...options, url: String(address) }));
        return reply == null ? { code: 0, headers: {}, content: '' } : JSON.parse(reply);
    };
    globalThis.req = request;
    globalThis._http = request;
    globalThis.http = (address, options = {}) => options.async === false
        ? request(address, options) : Promise.resolve(request(address, options));
    """

    private static let bootstrap = """
    import * as namespace from 'carcast:spider';
    const aliases = { home: 'homeContent', search: 'searchContent', detail: 'detailContent', play: 'playerContent' };
    globalThis.carCastCall = async (method, args, extension, key) => {
        const isFactory = typeof namespace.__jsEvalReturn === 'function';
        const spider = globalThis.__JS_SPIDER__ ?? (isFactory ? await namespace.__jsEvalReturn()
            : typeof namespace.default === 'function' ? await namespace.default() : namespace.default);
        if (!spider) throw new Error('The script exports no spider');
        if (typeof spider.init === 'function') {
            await spider.init(isFactory ? { stype: 3, skey: key, ext: extension } : extension);
        }
        const usesShortName = typeof spider[method] === 'function';
        const action = usesShortName ? spider[method] : spider[aliases[method]];
        if (typeof action !== 'function') {
            if (method === 'search') return { list: [] };
            throw new Error('Missing spider method: ' + method);
        }
        if (method === 'detail' && usesShortName) args = [args[0].join(',')];
        const result = await action.apply(spider, args);
        if (method !== 'home') return result;
        const recommendations = spider.homeVod ?? spider.homeVideoContent;
        if (typeof recommendations !== 'function') return result;
        const home = (typeof result === 'string' && result ? JSON.parse(result) : result) ?? {};
        try {
            const raw = await recommendations.call(spider);
            const videos = typeof raw === 'string' && raw ? JSON.parse(raw) : raw;
            if (videos?.list?.length) home.list = videos.list;
        } catch (error) {
            if (!home.list?.length && !home.class?.length) throw error;
        }
        return home;
    };
    """
}
