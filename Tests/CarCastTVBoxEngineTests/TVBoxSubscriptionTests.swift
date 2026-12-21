import Foundation
import Testing
@testable import CarCastTVBoxEngine

@Test func preservesSearchEligibilityWithoutDroppingBrowseOnlySites() throws {
    let data = Data(#"""
    {"sites":[
        {"name":"Browse only","api":"csp_List","searchable":0},
        {"name":"Search","api":"./source.py","searchable":"1"},
        {"name":"Default","api":"./source.js"},
        {"name":"Disabled","api":"csp_Demo","searchable":false}
    ]}
    """#.utf8)
    let origin = try #require(URL(string: "https://example.com/test.json"))
    let sources = try TVBoxSubscriptionParser.parse(data, origin: origin).sources
    #expect(sources.map(\.searchable) == [false, true, nil, false])
}

@Test func parsesXiyunSourceKindsAndLives() throws {
    let data = Data("""
    {
      "name": "溪云",
      "spider": "./xiyun1218.jar;md5;0123456789abcdef0123456789abcdef",
      "sites": [
        {"key":"cms","name":"CMS","type":1,"api":"https://example.com/api"},
        {"key":"js","name":"JS","type":3,"api":"./source.js?version=1"},
        {"key":"py","name":"Python","type":3,"api":"https://example.com/source.py"},
        {"key":"jar","name":"JAR","type":3,"api":"csp_Demo"},
        {"key":"site-archive","name":"Site archive","type":3,"api":"csp_Demo","jar":"./override.jar"},
        {"key":"archive-api","name":"Archive API","type":3,"api":"./api.jar"}
      ],
      "lives": [{"name":"Live","type":0,"url":"./live.m3u"}]
    }
    """.utf8)

    let subscription = try TVBoxSubscriptionParser.parse(
        data,
        origin: URL(string: "https://example.com/config/xiyun.json")!
    )

    #expect(subscription.name == "溪云")
    #expect(subscription.globalSpider?.absoluteString == "https://example.com/config/xiyun1218.jar")
    #expect(subscription.sourceCount == 6)
    #expect(subscription.sourceCount(for: .cmsJSON) == 1)
    #expect(subscription.sourceCount(for: .javascript) == 1)
    #expect(subscription.sourceCount(for: .python) == 1)
    #expect(subscription.sourceCount(for: .jar) == 3)
    #expect(subscription.sources.first(where: { $0.runtime == .jar })?.resolvedURL == nil)
    #expect(subscription.sources.filter { $0.runtime == .jar }.compactMap { $0.archiveURL?.lastPathComponent }
        == ["xiyun1218.jar", "override.jar", "api.jar"])
    #expect(subscription.sources.first(where: { $0.runtime == .javascript })?.archiveURL == nil)
    #expect(subscription.lives.first?.url.absoluteString == "https://example.com/config/live.m3u")
}

@Test func keepsDistinctCSPSourcesWithTheSamePluginIdentifier() throws {
    let data = Data("""
    {"sites":[
      {"key":"music","name":"哔哩音乐","type":3,"api":"csp_Bili"},
      {"key":"books","name":"哔哩听书","type":3,"api":"csp_Bili"}
    ]}
    """.utf8)
    let subscription = try TVBoxSubscriptionParser.parse(
        data,
        origin: URL(string: "https://example.com/config.json")!
    )
    #expect(subscription.sources.map(\.name) == ["哔哩音乐", "哔哩听书"])
}

@Test func keepsDifferentT4ExtensionsForTheSameEndpoint() throws {
    let data = Data("""
    {"sites":[
      {"key":"source","type":4,"api":"./api","ext":"./a.json"},
      {"key":"source","type":4,"api":"./api","ext":"./b.json"}
    ]}
    """.utf8)
    let origin = try #require(URL(string: "https://example.com/config.json"))
    let sources = try TVBoxSubscriptionParser.parse(data, origin: origin).sources

    #expect(sources.map(\.extensionValue) == ["./a.json", "./b.json"])
    #expect(sources.first?.name == "source")
    #expect(Set(sources.map(\.id)).count == 2)
}
