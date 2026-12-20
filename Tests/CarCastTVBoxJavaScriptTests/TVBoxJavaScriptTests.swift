import CarCastTVBoxJavaScript
import Foundation
import Testing

@Test func runsCatalogSearchDetailAndPlaybackOnASuppliedModule() throws {
    let source = """
    export default {
        init(extension) { this.extension = extension; },
        homeContent() { return { class: [{ type_id: 'demo', type_name: this.extension }] }; },
        searchContent(keyword, quick, page) { return { list: page === 1 ? [{ vod_id: keyword }] : [] }; },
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

@Test func loadsRelativeModulesAndUsesTheSuppliedTransportForCatVodRequests() throws {
    let scriptURL = try #require(URL(string: "https://example.test/catalog/main.js"))
    let source = """
    import { endpoint } from './helpers/config.js';
    export default {
        home() {
            const blocked = req('http://127.0.0.1/private');
            if (blocked.code !== 0) throw new Error('Unexpected access');
            const result = req(endpoint, {
                method: 'POST', postType: 'json', data: { id: 42 }, redirect: false,
                headers: { Accept: 'application/json', Cookie: 'private', Authorization: 'private' }
            });
            if (result.headers['set-cookie']) throw new Error('Unexpected credential');
            return JSON.parse(result.content);
        }
    };
    """
    var paths: [String] = []
    let data = try TVBoxJavaScript.response(from: source, to: .home, scriptURL: scriptURL) { request, redirects in
        let url = try #require(request.url)
        paths.append(url.path)
        #expect(!redirects)
        #expect(!request.httpShouldHandleCookies)
        let content: String
        switch url.path {
        case "/catalog/helpers/config.js":
            #expect(request.httpMethod == "GET")
            content = "export { endpoint } from '../endpoint.js';"
        case "/catalog/endpoint.js":
            content = "export const endpoint = './api';"
        case "/catalog/api":
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
            #expect(request.value(forHTTPHeaderField: "Cookie") == nil)
            #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
            #expect(request.httpBody == Data(#"{"id":42}"#.utf8))
            content = #"{"list":[{"vod_id":"42"}]}"#
        default:
            Issue.record("Unexpected module or request address")
            content = "{}"
        }
        let response = try #require(HTTPURLResponse(url: url, statusCode: 200,
                                                   httpVersion: nil, headerFields: ["Set-Cookie": "test=private"]))
        return (Data(content.utf8), response)
    }
    #expect(paths == ["/catalog/helpers/config.js", "/catalog/endpoint.js", "/catalog/api"])
    #expect(String(decoding: data, as: UTF8.self).contains(#""vod_id":"42""#))
}
