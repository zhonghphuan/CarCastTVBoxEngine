import CarCastTVBoxJavaScript
import Foundation
import Testing

@Test func runsCatalogSearchDetailAndPlaybackOnASuppliedModule() throws {
    let source = """
    export default {
        init(extension) { this.extension = extension; },
        homeContent() { return { class: [{ type_id: 'demo', type_name: this.extension }] }; },
        searchContent(keyword) { return { list: [{ vod_id: keyword }] }; },
        detailContent(ids) { return JSON.stringify({ ids }); },
        playerContent(flag, id) { return { parse: 0, url: 'https://example.test/' + flag + '/' + id + '.m3u8' }; }
    };
    """
    let home = try TVBoxJavaScript.response(from: source, to: .home, extensionValue: "Sample")
    let search = try TVBoxJavaScript.response(from: source, to: .search(keyword: "现场测试"))
    let detail = try TVBoxJavaScript.response(from: source, to: .detail(ids: ["A"]))
    let playback = try TVBoxJavaScript.response(from: source, to: .playback(flag: "direct", id: "A"))

    #expect(String(decoding: home, as: UTF8.self).contains("Sample"))
    #expect(String(decoding: search, as: UTF8.self).contains("现场测试"))
    #expect(String(decoding: detail, as: UTF8.self) == #"{"ids":["A"]}"#)
    let episode = try #require(JSONSerialization.jsonObject(with: playback) as? [String: Any])
    #expect(episode["url"] as? String == "https://example.test/direct/A.m3u8")
}

@Test func refusesExternalModulesAndInterruptsInfiniteExecution() throws {
    let external = "import 'https://example.test/module.js'; export default {};"
    #expect(throws: TVBoxJavaScriptError.self) {
        try TVBoxJavaScript.response(from: external, to: .home)
    }

    let loop = "export default { homeContent() { for (;;) {} } };"
    do {
        _ = try TVBoxJavaScript.response(from: loop, to: .home)
        Issue.record("The loop should hit the interpreter deadline.")
    } catch TVBoxJavaScriptError.scriptFailed(let message) {
        #expect(message.contains("interrupted"))
    }
}

@Test func runsCatVodFactoryWithShortMethodsAndHomeRecommendations() throws {
    let source = """
    export function __jsEvalReturn() {
        return {
            init(settings) { this.key = settings.skey; this.ext = settings.ext; },
            home() { return { class: [{ type_id: this.key }] }; },
            homeVod() { return { list: [{ vod_id: this.ext }] }; },
            detail(ids) { return { ids }; }
        };
    }
    """
    let home = try TVBoxJavaScript.response(from: source, to: .home, extensionValue: "catalog", sourceKey: "example")
    let detail = try TVBoxJavaScript.response(from: source, to: .detail(ids: ["one", "two"]))
    let search = try TVBoxJavaScript.response(from: source, to: .search(keyword: "example"))
    #expect(String(decoding: home, as: UTF8.self).contains("example"))
    #expect(String(decoding: home, as: UTF8.self).contains("catalog"))
    #expect(String(decoding: detail, as: UTF8.self) == #"{"ids":"one,two"}"#)
    #expect(String(decoding: search, as: UTF8.self) == #"{"list":[]}"#)
}
