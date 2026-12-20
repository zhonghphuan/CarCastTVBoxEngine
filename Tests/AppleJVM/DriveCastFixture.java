package com.github.catvod.spider;

import android.content.Context;
import com.github.catvod.crawler.Spider;
import java.util.List;

public class DriveCastFixture extends Spider {
    private String media;

    @Override public void init(Context context, String extension) {
        media = extension;
    }

    @Override public String homeContent(boolean filter) {
        return "{\"class\":[{\"type_id\":\"demo\",\"type_name\":\"Fixture\"}]}";
    }

    @Override public String homeVideoContent() {
        return "{\"list\":[{\"vod_id\":\"fixture\",\"vod_name\":\"DriveCast fixture\"}]}";
    }

    @Override public String searchContent(String query, boolean quick) {
        return "样本".equals(query) ? homeVideoContent() : "{\"list\":[]}";
    }

    @Override public String detailContent(List<String> ids) {
        if (!ids.contains("fixture")) return "{\"list\":[]}";
        return "{\"list\":[{\"vod_id\":\"fixture\",\"vod_name\":\"DriveCast fixture\","
            + "\"vod_play_from\":\"local\",\"vod_play_url\":\"样本$episode\"}]}";
    }

    @Override public String playerContent(String flag, String id, List<String> flags) {
        if (!"local".equals(flag) || !"episode".equals(id)) return "{}";
        return "{\"parse\":0,\"url\":\"" + media + "\"}";
    }
}
