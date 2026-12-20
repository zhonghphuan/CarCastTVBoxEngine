import Foundation

final class TVBoxJavaScriptHost {
    private static let responseLimit = 2 * 1024 * 1024
    private static let requestLimit = 12
    private static let allowedHeaders: Set<String> = [
        "accept", "accept-language", "content-type", "origin", "range", "referer", "user-agent",
    ]
    private let source: String
    private let scriptURL: URL?
    private let transport: TVBoxJavaScript.Transport?
    private let deadline = ProcessInfo.processInfo.systemUptime + 12
    private var requests = 0
    private var receivedBytes = 0

    init(source: String, scriptURL: URL?, transport: TVBoxJavaScript.Transport?) {
        self.source = source
        self.scriptURL = scriptURL
        self.transport = transport
    }

    var remainingTime: TimeInterval { max(0, deadline - ProcessInfo.processInfo.systemUptime) }

    func reply(to operation: String, argument: String) -> String? {
        switch operation {
        case "resolve":
            let names = argument.split(separator: "\n", maxSplits: 1)
            guard names.count == 2 else { return nil }
            let parent = String(names[0])
            let name = String(names[1])
            if parent == "carcast:bootstrap", name == "carcast:spider" { return name }
            guard transport != nil else { return nil }
            let baseURL = parent == "carcast:spider" ? scriptURL : URL(string: parent)
            return Self.httpsURL(name, relativeTo: baseURL)?.absoluteString
        case "module":
            if argument == "carcast:spider" { return source }
            guard let url = Self.httpsURL(argument),
                  let (data, response) = load(URLRequest(url: url), followsRedirects: false),
                  (200...299).contains(response.statusCode),
                  response.mimeType?.lowercased() != "text/html",
                  !data.contains(0) else { return nil }
            return String(data: data, encoding: .utf8)
        case "http":
            return httpResponse(argument)
        default:
            return nil
        }
    }

    private func httpResponse(_ argument: String) -> String? {
        guard argument.utf8.count <= 128 * 1024,
              let options = (try? JSONSerialization.jsonObject(with: Data(argument.utf8))) as? [String: Any],
              let address = options["url"] as? String,
              let url = Self.httpsURL(address, relativeTo: scriptURL) else { return nil }
        var request = URLRequest(url: url)
        let method = (options["method"] as? String ?? "GET").uppercased()
        guard ["GET", "HEAD", "POST"].contains(method) else { return nil }
        request.httpMethod = method
        let headers = options["headers"] as? [String: String] ?? options["header"] as? [String: String] ?? [:]
        for (name, value) in headers where Self.allowedHeaders.contains(name.lowercased())
            && value.rangeOfCharacter(from: .controlCharacters) == nil {
            request.setValue(value, forHTTPHeaderField: name)
        }
        if method == "POST" {
            if let body = (options["body"] ?? options["data"]) as? String {
                request.httpBody = Data(body.utf8)
            } else if let fields = options["data"] as? [String: Any] {
                if options["postType"] as? String == "json"
                    || request.value(forHTTPHeaderField: "Content-Type")?.contains("application/json") == true {
                    request.httpBody = try? JSONSerialization.data(withJSONObject: fields)
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                } else {
                    var form = URLComponents()
                    form.queryItems = fields.sorted { $0.key < $1.key }.map {
                        URLQueryItem(name: $0.key, value: String(describing: $0.value))
                    }
                    request.httpBody = form.percentEncodedQuery.map {
                        Data($0.replacingOccurrences(of: "+", with: "%2B").utf8)
                    }
                    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
                }
            }
        }

        let followsRedirects = (options["redirect"] as? NSNumber)?.boolValue ?? true
        guard let (data, response) = load(request, followsRedirects: followsRedirects) else { return nil }
        var responseHeaders: [String: String] = [:]
        for (name, value) in response.allHeaderFields {
            guard let name = name as? String, let value = value as? String,
                  name.caseInsensitiveCompare("Set-Cookie") != .orderedSame,
                  name.caseInsensitiveCompare("Set-Cookie2") != .orderedSame else { continue }
            responseHeaders[name.lowercased()] = value
        }
        let content = (options["buffer"] as? NSNumber)?.intValue == 2
            ? data.base64EncodedString() : String(decoding: data, as: UTF8.self)
        let payload: [String: Any] = [
            "code": response.statusCode, "headers": responseHeaders,
            "content": content, "url": response.url?.absoluteString ?? address,
        ]
        return (try? JSONSerialization.data(withJSONObject: payload)).map { String(decoding: $0, as: UTF8.self) }
    }

    private func load(_ request: URLRequest, followsRedirects: Bool) -> (Data, HTTPURLResponse)? {
        let timeLeft = remainingTime
        guard let transport, requests < Self.requestLimit, receivedBytes < Self.responseLimit, timeLeft > 0 else {
            return nil
        }
        requests += 1
        var bounded = request
        bounded.timeoutInterval = min(8, timeLeft)
        bounded.httpShouldHandleCookies = false
        guard let (data, response) = try? transport(bounded, followsRedirects),
              let finalURL = response.url,
              Self.httpsURL(finalURL.absoluteString) != nil,
              data.count <= Self.responseLimit - receivedBytes else { return nil }
        receivedBytes += data.count
        return (data, response)
    }

    private static func httpsURL(_ address: String, relativeTo base: URL? = nil) -> URL? {
        guard address.utf8.count <= 4096, !address.contains("\\"),
              let url = URL(string: address, relativeTo: base)?.absoluteURL,
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
              parts.scheme?.lowercased() == "https", parts.user == nil, parts.password == nil,
              let host = parts.host?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")),
              host.contains("."), !host.hasSuffix(".local"), !host.hasSuffix(".localhost"),
              !host.hasSuffix(".internal"), host.last?.isLetter == true else { return nil }
        parts.fragment = nil
        return parts.url
    }
}
