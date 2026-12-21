"""CatVod HTTP helpers for approved Python sources."""


class Spider:
    def init(self, extend=""):
        pass

    def fetch(self, url, headers=None, **options):
        import requests

        method = options.pop("method", "GET")
        timeout = options.pop("timeout", 10)
        # TVBox scripts use both requests-style seconds and millisecond timeouts.
        if isinstance(timeout, (int, float)) and timeout >= 1000:
            timeout /= 1000
        if isinstance(timeout, (int, float)) and timeout > 0:
            timeout = min(timeout, 10)
        return requests.request(method, url, headers=headers, timeout=timeout, **options)
