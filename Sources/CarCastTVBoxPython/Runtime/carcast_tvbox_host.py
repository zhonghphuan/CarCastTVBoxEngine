"""CatVod method dispatch for trusted Python source revisions."""

import inspect
import json
import os
import sys
import time

# The isolated interpreter skips site.py. Load only the app's bundled packages.
_packages = os.path.join(os.path.dirname(sys.executable), "PythonHost", "site-packages")
if os.path.isdir(_packages) and _packages not in sys.path:
    sys.path.append(_packages)


def _invoke(method, arguments):
    signature = inspect.signature(method)
    # Some older spiders omit the search page argument.
    for count in range(len(arguments), -1, -1):
        try:
            signature.bind(*arguments[:count])
        except TypeError:
            continue
        return method(*arguments[:count])
    raise TypeError("Unsupported spider method signature")


def handle(message):
    previous_trace = sys.gettrace()
    stop = time.monotonic() + 15

    def check_time(frame, event, arg):
        if time.monotonic() >= stop:
            raise TimeoutError("The Python method exceeded its execution budget")
        return check_time

    try:
        request = json.loads(message)
        method = request["method"]
        if method not in {"homeContent", "searchContent", "detailContent", "playerContent"}:
            raise ValueError("Unsupported spider method")
        namespace = {"__name__": "carcast_spider"}
        sys.settrace(check_time)
        exec(compile(request["source"], "<tvbox-spider>", "exec"), namespace)
        spider = namespace["Spider"]()
        initialize = getattr(spider, "init", None)
        if callable(initialize):
            _invoke(initialize, [request["extension"]])
        result = _invoke(getattr(spider, method), request["args"])
        if method == "homeContent" and hasattr(spider, "homeVideoContent"):
            home = json.loads(result) if isinstance(result, str) else result
            if isinstance(home, dict) and not home.get("list"):
                videos = _invoke(spider.homeVideoContent, [])
                videos = json.loads(videos) if isinstance(videos, str) else videos
                if isinstance(videos, dict) and videos.get("list"):
                    home["list"] = videos["list"]
                result = home
        encoded = result if isinstance(result, str) else json.dumps(result, allow_nan=False)
        if len(encoded.encode("utf-8")) > 2 * 1024 * 1024:
            raise ValueError("Spider response exceeded the data budget")
        return json.dumps({"result": encoded})
    except ModuleNotFoundError as error:
        return json.dumps({"error": "Missing Python module: " + str(error.name)})
    except (Exception, SystemExit) as error:
        return json.dumps({"error": type(error).__name__})
    finally:
        sys.settrace(previous_trace)
