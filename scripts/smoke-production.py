#!/usr/bin/env python3
import argparse
import json
from html.parser import HTMLParser
from urllib.error import HTTPError
from urllib.parse import urljoin
from urllib.request import urlopen


class Scripts(HTMLParser):
    def __init__(self):
        super().__init__()
        self.sources = []

    def handle_starttag(self, tag, attrs):
        if tag == "script" and (source := dict(attrs).get("src")):
            self.sources.append(source)


def fetch(url, content_types):
    with urlopen(url, timeout=10) as response:
        if response.status != 200 or response.headers.get_content_type() not in content_types:
            raise SystemExit(f"Unexpected response from {url}: {response.status} {response.headers.get('Content-Type')}")
        return response.read()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("origin", help="Gateway origin, for example http://127.0.0.1:18080")
    parser.add_argument("--web-path", default="web-app-1")
    parser.add_argument("--api-path", default="server-app-1")
    options = parser.parse_args()
    origin = options.origin.rstrip("/")
    web_url = f"{origin}/{options.web_path.strip('/')}/"
    health_url = f"{origin}/{options.api_path.strip('/')}/health"

    if json.loads(fetch(health_url, {"application/json"})).get("ok") is not True:
        raise SystemExit(f"API is unhealthy at {health_url}")

    html = Scripts()
    html.feed(fetch(web_url, {"text/html"}).decode("utf-8"))
    asset_prefix = f"{web_url}static/js/"
    scripts = [urljoin(web_url, source) for source in html.sources]
    asset = next((url for url in scripts if url.startswith(asset_prefix)), None)
    if not asset:
        raise SystemExit(f"No generated JavaScript under {asset_prefix}")
    if not fetch(asset, {"application/javascript", "text/javascript"}):
        raise SystemExit(f"Empty JavaScript asset at {asset}")

    missing_asset = f"{asset_prefix}smoke-test-missing.js"
    try:
        with urlopen(missing_asset, timeout=10):
            raise SystemExit(f"Expected 404 for {missing_asset}")
    except HTTPError as error:
        if error.code != 404:
            raise

    print(f"Production smoke passed for {health_url} and {asset}")


if __name__ == "__main__":
    main()
