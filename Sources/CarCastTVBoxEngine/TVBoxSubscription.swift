import Foundation
import CryptoKit

public enum TVBoxRuntimeKind: String, Codable, Hashable, Sendable {
    case cmsXML
    case cmsJSON
    case t4
    case javascript
    case python
    case jar
    case unknown

    public init(api: String, type: Int?) {
        let identifier = api.lowercased()
        let path = URLComponents(string: api)?.path.lowercased() ?? identifier
        if identifier.hasPrefix("csp_") || path.hasSuffix(".jar") {
            self = .jar
        } else if path.hasSuffix(".js") || path.hasSuffix(".js.md5") || path.hasSuffix(".mjs") {
            self = .javascript
        } else if identifier.hasPrefix("py_") || path.hasSuffix(".py") {
            self = .python
        } else {
            switch type {
            case 0: self = .cmsXML
            case 1: self = .cmsJSON
            case 4: self = .t4
            default: self = .unknown
            }
        }
    }
}

public struct TVBoxSourceDescriptor: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let key: String
    public let name: String
    public let type: Int?
    public let api: String
    public let resolvedURL: URL?
    public let runtime: TVBoxRuntimeKind
    public let extensionValue: String?
    public let archiveURL: URL?
    public let searchable: Bool?

    public init(key: String, name: String, type: Int?, api: String, resolvedURL: URL?,
                runtime: TVBoxRuntimeKind, extensionValue: String? = nil, archiveURL: URL? = nil,
                searchable: Bool? = nil) {
        self.key = key
        self.name = name
        self.type = type
        self.api = api
        self.resolvedURL = resolvedURL
        self.runtime = runtime
        self.extensionValue = extensionValue
        self.archiveURL = archiveURL
        self.searchable = searchable
        let sourceID = "\(key)\u{0}\(api)\u{0}\(name)"
        id = extensionValue.map { sourceID + "\u{0}" + SHA256.hash(data: Data($0.utf8)).description } ?? sourceID
    }
}

public struct TVBoxLiveDescriptor: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let url: URL
    public let type: Int?

    public init(name: String, url: URL, type: Int?) {
        self.name = name
        self.url = url
        self.type = type
        id = "\(name)\u{0}\(url.absoluteString)"
    }
}

public struct TVBoxSubscription: Codable, Hashable, Sendable {
    public let name: String?
    public let origin: URL
    public let globalSpider: URL?
    public let sources: [TVBoxSourceDescriptor]
    public let lives: [TVBoxLiveDescriptor]

    public var sourceCount: Int { sources.count }

    public func sourceCount(for runtime: TVBoxRuntimeKind) -> Int {
        sources.filter { $0.runtime == runtime }.count
    }
}

public enum TVBoxSubscriptionError: Error, Equatable, LocalizedError, Sendable {
    case invalidJSON
    case noSources
    case relativeAddress
    case invalidAddress

    public var errorDescription: String? {
        switch self {
        case .invalidJSON: "The TVBox subscription is not valid JSON."
        case .noSources: "The TVBox subscription contains no sites."
        case .relativeAddress: "A relative TVBox address needs the subscription URL."
        case .invalidAddress: "The TVBox subscription contains an invalid address."
        }
    }
}

public enum TVBoxSubscriptionParser {
    public static func parse(_ data: Data, origin: URL) throws -> TVBoxSubscription {
        let root = try rootObject(from: data)
        guard let rawSites = root["sites"] as? [[String: Any]], !rawSites.isEmpty else {
            throw TVBoxSubscriptionError.noSources
        }

        let globalSpider = stringValue(root["spider"]).flatMap { resolveArchive($0, relativeTo: origin) }
        var sources: [TVBoxSourceDescriptor] = []
        var seen = Set<String>()
        for raw in rawSites {
            guard let api = stringValue(raw["api"]) else { continue }
            let key = stringValue(raw["key"]) ?? api
            let type = integerValue(raw["type"])
            let runtime = TVBoxRuntimeKind(api: api, type: type)
            let resolvedURL: URL?
            if api.lowercased().hasPrefix("csp_") {
                resolvedURL = nil
            } else {
                guard let address = resolve(api, relativeTo: origin) else {
                    throw api.hasPrefix(".") ? TVBoxSubscriptionError.relativeAddress : TVBoxSubscriptionError.invalidAddress
                }
                resolvedURL = address
            }
            let name = stringValue(raw["name"]) ?? stringValue(raw["key"]) ?? resolvedURL?.host ?? api
            let archiveURL: URL?
            if runtime != .jar {
                archiveURL = nil
            } else if let declaredArchive = stringValue(raw["jar"]) {
                archiveURL = resolveArchive(declaredArchive, relativeTo: origin)
            } else if resolvedURL != nil {
                archiveURL = resolveArchive(api, relativeTo: origin)
            } else {
                archiveURL = globalSpider
            }
            let source = TVBoxSourceDescriptor(
                key: key,
                name: name,
                type: type,
                api: api,
                resolvedURL: resolvedURL,
                runtime: runtime,
                extensionValue: stringValue(raw["ext"]) ?? jsonString(raw["ext"]),
                archiveURL: archiveURL,
                searchable: searchFlag(raw["searchable"])
            )
            if seen.insert(source.id).inserted { sources.append(source) }
        }
        guard !sources.isEmpty else { throw TVBoxSubscriptionError.noSources }

        let lives = parseLives(root["lives"], relativeTo: origin)
        return TVBoxSubscription(
            name: stringValue(root["name"]) ?? stringValue(root["title"]),
            origin: origin,
            globalSpider: globalSpider,
            sources: sources,
            lives: lives
        )
    }

    private static func rootObject(from data: Data) throws -> [String: Any] {
        var bytes = [UInt8](data)
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes.removeFirst(3) }
        if let marker = envelopeStart(bytes),
           let decoded = Data(base64Encoded: Data(bytes[marker...])) {
            bytes = [UInt8](decoded)
        }
        guard let object = try? JSONSerialization.jsonObject(with: Data(bytes), options: [.fragmentsAllowed]),
              let root = object as? [String: Any] else {
            throw TVBoxSubscriptionError.invalidJSON
        }
        return root
    }

    private static func envelopeStart(_ bytes: [UInt8]) -> Int? {
        guard bytes.count > 10 else { return nil }
        func isAlphaNumeric(_ byte: UInt8) -> Bool {
            (48...57).contains(byte) || (65...90).contains(byte) || (97...122).contains(byte)
        }
        for index in 8..<(bytes.count - 1) where bytes[index] == 42 && bytes[index + 1] == 42 {
            if bytes[(index - 8)..<index].allSatisfy(isAlphaNumeric) { return index + 2 }
        }
        return nil
    }

    private static func parseLives(_ value: Any?, relativeTo origin: URL) -> [TVBoxLiveDescriptor] {
        guard let entries = value as? [[String: Any]] else { return [] }
        var result: [TVBoxLiveDescriptor] = []
        var seen = Set<URL>()
        for entry in entries {
            guard let rawURL = stringValue(entry["url"]), let url = resolve(rawURL, relativeTo: origin),
                  seen.insert(url).inserted else { continue }
            result.append(TVBoxLiveDescriptor(
                name: stringValue(entry["name"]) ?? url.lastPathComponent,
                url: url,
                type: integerValue(entry["type"])
            ))
        }
        return result
    }

    public static func resolveArchive(_ value: String, relativeTo origin: URL?) -> URL? {
        let address = value.range(of: ";md5;", options: .caseInsensitive).map { String(value[..<$0.lowerBound]) } ?? value
        guard let url = resolve(address, relativeTo: origin), url.user == nil, url.password == nil else { return nil }
        return url
    }

    private static func resolve(_ value: String, relativeTo origin: URL?) -> URL? {
        let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        let address = raw.hasPrefix("//") ? "\(origin?.scheme ?? "https"):" + raw : raw
        guard let url = URL(string: address, relativeTo: origin)?.absoluteURL,
              ["http", "https"].contains(url.scheme?.lowercased()), url.host != nil else { return nil }
        return url
    }

    private static func stringValue(_ value: Any?) -> String? {
        guard let value else { return nil }
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    public static func searchFlag(_ value: Any?) -> Bool? {
        if let flag = integerValue(value) { return flag != 0 }
        return stringValue(value).flatMap { Bool($0.lowercased()) }
    }

    private static func integerValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = stringValue(value) { return Int(string) }
        return nil
    }

    private static func jsonString(_ value: Any?) -> String? {
        guard let value, JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
