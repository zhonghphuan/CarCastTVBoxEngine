package carcast.fixture;

public class Catalog {
    public static String home() {
        return "{\"list\":[{\"vod_id\":\"fixture\",\"vod_name\":\"Owned fixture\"}]}";
    }

    public static String search(String query) {
        if ("样本".equals(query)) return home();
        return "{\"list\":[]}";
    }

    public static String detail(String identifier) {
        if (!"fixture".equals(identifier)) throw new IllegalArgumentException("unknown fixture");
        return "{\"list\":[{\"vod_id\":\"fixture\",\"vod_play_from\":\"local\",\"vod_play_url\":\"Part 1$fixture\"}]}";
    }

    public static String play(String line, String identifier) {
        if (!"local".equals(line) || !"fixture".equals(identifier)) {
            throw new IllegalArgumentException("unknown fixture");
        }
        return "{\"parse\":0,\"url\":\"https://media.example.test/fixture.m3u8\"}";
    }
}
