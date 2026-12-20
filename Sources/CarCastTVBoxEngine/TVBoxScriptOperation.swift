public enum TVBoxScriptOperation: Sendable {
    case home
    case search(keyword: String)
    case detail(ids: [String])
    case playback(flag: String, id: String)
}
