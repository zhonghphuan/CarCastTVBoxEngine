import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Path;

public class RuntimeSpike {
    public static String run() throws Exception {
        Path archive = Path.of(System.getProperty("java.home")).getParent().resolve("carcast-demo.jar");
        try (var loader = new URLClassLoader(new URL[]{ archive.toUri().toURL() }, RuntimeSpike.class.getClassLoader())) {
            Class<?> catalog = loader.loadClass("carcast.fixture.Catalog");
            return "{\"jvm\":\"OpenJDK Zero\",\"home\":" + catalog.getMethod("home").invoke(null)
                + ",\"search\":" + catalog.getMethod("search", String.class).invoke(null, "样本")
                + ",\"detail\":" + catalog.getMethod("detail", String.class).invoke(null, "fixture")
                + ",\"play\":" + catalog.getMethod("play", String.class, String.class).invoke(null, "local", "fixture") + "}";
        }
    }
}
