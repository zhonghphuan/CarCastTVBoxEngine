import CarCastTVBoxEngine
import CryptoKit
import Darwin
import Foundation

public enum TVBoxJarError: Error, Sendable {
    case unavailable
    case invalidArchive
    case invalidSource
    case invalidResponse
    case pluginFailed(String)
}

/// Runs an explicitly trusted CatVod archive through Yingxia's bundled JVM.
/// A loaded archive executes with the host application's permissions.
public enum TVBoxJar {
    public static let archiveByteLimit = 32 * 1024 * 1024
    private static let executor = DispatchQueue(label: "CarCastTVBoxEngine.Jar", qos: .userInitiated)

    public static var isAvailable: Bool {
        NativeHost.shared != nil
            && Bundle.main.url(forResource: "host", withExtension: "jar", subdirectory: "JavaHost") != nil
    }

    public static func response(
        fromTrustedArchive archive: Data, sourceID: String, pluginID: String, sourceKey: String,
        extensionValue: String, to operation: TVBoxScriptOperation
    ) async throws -> Data {
        try Task.checkCancellation()
        guard archive.count <= archiveByteLimit, archive.starts(with: [0x50, 0x4B, 0x03, 0x04]) else {
            throw TVBoxJarError.invalidArchive
        }
        let className = pluginID.dropFirst(4)
        guard pluginID.hasPrefix("csp_"), !className.isEmpty,
              className.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0)
                  || (97...122).contains($0) || $0 == 95 || $0 == 36 }) else {
            throw TVBoxJarError.invalidSource
        }
        let result: Data = try await withCheckedThrowingContinuation { continuation in
            executor.async {
                let done = DispatchSemaphore(value: 0)
                let thread = Thread {
                    defer { done.signal() }
                    continuation.resume(with: Result {
                        try dispatch(archive, sourceID: sourceID, pluginID: pluginID, sourceKey: sourceKey,
                                     extensionValue: extensionValue, operation: operation)
                    })
                }
                thread.stackSize = 8 * 1024 * 1024
                thread.qualityOfService = .userInitiated
                thread.start()
                done.wait()
            }
        }
        try Task.checkCancellation()
        return result
    }

    private static func dispatch(
        _ archive: Data, sourceID: String, pluginID: String, sourceKey: String,
        extensionValue: String, operation: TVBoxScriptOperation
    ) throws -> Data {
        guard isAvailable, let resources = Bundle.main.resourcePath, let native = NativeHost.shared else {
            throw TVBoxJarError.unavailable
        }
        let manager = FileManager.default
        let root = try manager.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("CarCastTVBoxJar", isDirectory: true)
        let digest = SHA256.hash(data: archive).map { String(format: "%02x", $0) }.joined()
        let profile = SHA256.hash(data: Data(sourceID.utf8)).map { String(format: "%02x", $0) }.joined()
        let identifier = profile + "-" + digest
        let archiveFolder = root.appendingPathComponent("Archives", isDirectory: true)
        try manager.createDirectory(at: archiveFolder, withIntermediateDirectories: true)
        let archiveFile = archiveFolder.appendingPathComponent(digest + ".jar")
        if (try? Data(contentsOf: archiveFile, options: .mappedIfSafe)) != archive {
            try archive.write(to: archiveFile, options: .atomic)
        }
        let job = root.appendingPathComponent(identifier, isDirectory: true)
        try manager.createDirectory(at: job, withIntermediateDirectories: true)
        let params: [String: String]
        switch operation {
        case .home: params = [:]
        case let .search(keyword): params = ["wd": keyword, "pg": "1"]
        case let .detail(ids): params = ["ids": ids.joined(separator: ",")]
        case let .playback(flag, id): params = ["play": id, "flag": flag]
        }
        let request: [String: Any] = [
            "session": identifier, "runtime": digest, "jar": archiveFile.path, "cache": job.path,
            "runtimeCache": root.appendingPathComponent("Runtimes/" + digest).path,
            "conversionCache": root.appendingPathComponent("Converted").path,
            "profile": root.appendingPathComponent("Profiles/" + profile).path,
            "api": pluginID, "key": sourceKey, "ext": extensionValue,
            "deadline": 45, "params": params,
        ]
        let input = try JSONSerialization.data(withJSONObject: request)
        let output = try native.call(resources: resources, input: String(decoding: input, as: UTF8.self))
        guard let envelope = try JSONSerialization.jsonObject(with: output) as? [String: Any] else {
            throw TVBoxJarError.invalidResponse
        }
        if let error = envelope["error"] as? String { throw TVBoxJarError.pluginFailed(error) }
        if let result = envelope["result"] as? String { return Data(result.utf8) }
        guard let result = envelope["result"], JSONSerialization.isValidJSONObject(result) else {
            throw TVBoxJarError.invalidResponse
        }
        return try JSONSerialization.data(withJSONObject: result)
    }

    private struct NativeHost: Sendable {
        typealias EntryPoint = @convention(c) (UnsafePointer<CChar>, UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>?
        let request: EntryPoint

        static let shared: NativeHost? = {
            guard let process = dlopen(nil, RTLD_NOW) else { return nil }
            defer { dlclose(process) }
            guard let symbol = dlsym(process, "TVAppleRuntimeRequest") else { return nil }
            return NativeHost(request: unsafeBitCast(symbol, to: EntryPoint.self))
        }()

        func call(resources: String, input: String) throws -> Data {
            try resources.withCString { path in
                try input.withCString { payload in
                    guard let output = request(path, payload) else { throw TVBoxJarError.invalidResponse }
                    defer { free(output) }
                    return Data(bytes: output, count: strlen(output))
                }
            }
        }
    }
}
