"""Verify the actual GitHub Pages responses. Run from the project root after deployment."""
from datetime import date
from pathlib import Path
from subprocess import check_output
from xml.etree import ElementTree

HOME = "https://userfast-0-09.github.io/StrengthBYelias-/"
NS = "{http://www.sitemaps.org/schemas/sitemap/0.9}"


def published(path, types):
    # Do not follow redirects. An HTML fallback, login wall or stale CDN response must fail.
    result = check_output([
        "curl", "--silent", "--show-error", "--fail", "--compressed", "--max-time", "25",
        "--write-out", "\\n%{http_code} %{content_type}", HOME + path,
    ])
    payload, info = result.rsplit(b"\n", 1)
    status, content_type = info.decode().split(" ", 1)
    if status != "200" or content_type.split(";")[0].strip().lower() not in types:
        raise ValueError(f"{path}: {info!r}")
    if payload != Path(path or "index.html").read_bytes():
        raise ValueError(f"{path or 'index.html'} differs from the checked-out version")
    print(HOME + path, info.decode())
    return payload.decode("utf-8")


def check():
    root = ElementTree.fromstring(published("sitemap.xml", {"application/xml", "text/xml"}))
    if root.tag != NS + "urlset" or len(root) != 1 or root[0].tag != NS + "url":
        raise ValueError("Expected one public URL in the sitemap namespace")
    entry = root[0]
    if [node.text for node in entry.findall(NS + "loc")] != [HOME]:
        raise ValueError("Only the public home page belongs in the sitemap")
    date.fromisoformat(entry.findtext(NS + "lastmod", ""))
    home = published("", {"text/html"})
    if 'rel="canonical" href="' + HOME + '"' not in home or "noindex" in home.lower():
        raise ValueError("Check the homepage canonical URL and indexing settings")
    if published("sitemap.txt", {"text/plain"}).splitlines() != [HOME]:
        raise ValueError("The plain text and XML sitemaps disagree")
    print("Public sitemap and homepage match. Check Google's processing separately.")


if __name__ == "__main__":
    check()
