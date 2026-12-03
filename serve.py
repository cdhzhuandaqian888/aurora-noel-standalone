#!/usr/bin/env python3
"""极光圣诞 · 本地静态服务器

浏览器规定 file:// 页面不能调用摄像头，所以本地要用 http://127.0.0.1 打开，
这样手势控制才能工作。默认端口 8083，被占用时自动往后找。
"""

import http.server
import os
import sys
import threading
import webbrowser

ROOT = os.path.dirname(os.path.abspath(__file__))
START_PORT = int(os.environ.get("PORT", "8083"))


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".html": "text/html; charset=utf-8",
        ".js": "text/javascript; charset=utf-8",
        ".mjs": "text/javascript; charset=utf-8",
        ".css": "text/css; charset=utf-8",
        ".json": "application/json; charset=utf-8",
        ".md": "text/plain; charset=utf-8",
        ".txt": "text/plain; charset=utf-8",
        ".bat": "text/plain; charset=utf-8",
        ".ps1": "text/plain; charset=utf-8",
        ".sh": "text/plain; charset=utf-8",
        ".wasm": "application/wasm",
        ".data": "application/octet-stream",
        ".tflite": "application/octet-stream",
        ".binarypb": "application/octet-stream",
    }

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt, *args):
        pass


def main():
    httpd = None
    port = START_PORT
    for candidate in range(START_PORT, START_PORT + 15):
        try:
            httpd = http.server.ThreadingHTTPServer(("127.0.0.1", candidate), Handler)
            port = candidate
            break
        except OSError:
            continue

    if httpd is None:
        print("没有可用端口（已尝试 %d - %d）。" % (START_PORT, START_PORT + 14))
        return 1

    url = "http://127.0.0.1:%d/" % port
    print()
    print("  极光圣诞 · 本地预览")
    print("  地址：%s" % url)
    print("  停止：按 Ctrl+C")
    print()

    if os.environ.get("NO_OPEN") != "1":
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
