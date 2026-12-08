#!/usr/bin/env python3
"""Check the static marketing site's crawlability, metadata and internal links.

No external packages or credentials. By default checks the checkout; --live also
checks production HTTP responses. This checks technical health, not rankings.
"""
import argparse
import json
from html.parser import HTMLParser
from pathlib import Path
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urljoin, urlsplit
from urllib.request import Request, urlopen, build_opener, HTTPRedirectHandler
import xml.etree.ElementTree as ET

ORIGIN = 'https://ode-kake.com'
ROOT = Path(__file__).resolve().parents[1] / 'firebase' / 'hosting'
NS = {'s': 'http://www.sitemaps.org/schemas/sitemap/0.9'}


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__()
        self.canonical, self.refs, self.images, self.schema = [], [], [], []
        self.ids, self.meta, self.title, self.h1 = set(), {}, '', 0
        self.lang, self.in_title, self.in_schema, self.buffer = '', False, False, ''
        self.feed(text)

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == 'html': self.lang = a.get('lang', '')
        if tag == 'title': self.in_title = True
        if tag == 'h1': self.h1 += 1
        if 'id' in a: self.ids.add(a['id'])
        if tag == 'meta': self.meta[a.get('name', a.get('property', ''))] = a.get('content', '')
        if tag == 'link' and a.get('rel') == 'canonical': self.canonical.append(a.get('href'))
        if tag == 'img': self.images.append(a)
        for attr in ('src', 'href'):
            if attr in a: self.refs.append(a[attr])
        if tag == 'script' and a.get('type') == 'application/ld+json':
            self.in_schema, self.buffer = True, ''

    def handle_data(self, text):
        if self.in_title: self.title += text
        if self.in_schema: self.buffer += text

    def handle_endtag(self, tag):
        if tag == 'title': self.in_title = False
        if tag == 'script' and self.in_schema:
            self.schema.append(json.loads(self.buffer))
            self.in_schema = False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--live', action='store_true')
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    errors, lines, cache = [], [], {}

    def check(ok, message):
        if not ok: errors.append(message)

    def read(path):
        if path in cache: return cache[path]
        if args.live:
            req = Request(ORIGIN + path, headers={'User-Agent': 'OdekakeTecho-SiteHealth/1.0'})
            for attempt in range(3):
                try:
                    with urlopen(req, timeout=25) as response:
                        data, headers = response.read(), response.headers
                        check(response.status == 200, f'{path}: HTTP {response.status}')
                        check('noindex' not in headers.get('X-Robots-Tag', '').lower(), f'{path}: X-Robots-Tag noindex')
                        check("frame-ancestors 'none'" in headers.get('Content-Security-Policy', ''), f'{path}: CSP missing')
                        if path.endswith('.html') or path == '/':
                            check('text/html' in headers.get('Content-Type', ''), f'{path}: wrong content type')
                    break
                except (URLError, TimeoutError):
                    if attempt == 2: raise
                    time.sleep(2)
        else:
            data = (ROOT / ('index.html' if path == '/' else path.lstrip('/'))).read_bytes()
        cache[path] = data
        return data

    try:
        sitemap = ET.fromstring(read('/sitemap.xml'))
        urls = [e.text for e in sitemap.findall('s:url/s:loc', NS)]
        check(bool(urls) and len(urls) == len(set(urls)), 'Sitemap is empty or has duplicates')
        check(all(u.startswith(ORIGIN + '/') for u in urls), 'Sitemap includes another origin')
        robots = read('/robots.txt').decode()
        check('Sitemap: ' + ORIGIN + '/sitemap.xml' in robots, 'robots.txt lacks sitemap')
        check(not any(line.strip().lower() == 'disallow: /' for line in robots.splitlines()), 'robots.txt blocks all crawling')
        expected = {ORIGIN + ('/' if p.name == 'index.html' else '/' + p.relative_to(ROOT).as_posix())
                    for p in ROOT.rglob('*.html') if p.name != '404.html' and not p.name.startswith('google')}
        check(set(urls) == expected, 'Sitemap and published page files differ')
        pages, titles, descriptions, linked = {}, [], [], set()
        for url in urls:
            path = urlsplit(url).path
            page = Page(read(path).decode())
            pages[path] = page
            check(page.lang == 'ja', f'{path}: lang missing')
            check(page.h1 == 1, f'{path}: expected one H1')
            check(bool(page.title.strip()), f'{path}: title missing')
            check(bool(page.meta.get('description', '').strip()), f'{path}: description missing')
            check(page.canonical == [url], f'{path}: canonical mismatch')
            check('noindex' not in page.meta.get('robots', '').lower(), f'{path}: noindex')
            titles.append(page.title)
            descriptions.append(page.meta.get('description'))
            for data in page.schema:
                check(data.get('@context') == 'https://schema.org', f'{path}: invalid schema context')
                for node in data.get('@graph', [data]):
                    check('aggregateRating' not in node and 'review' not in node, f'{path}: verify ratings manually before adding')
            if path == '/' or path.startswith('/guides/'):
                check(bool(page.schema), f'{path}: schema missing')
                check(page.meta.get('og:url') == url, f'{path}: og:url mismatch')
                check(bool(page.meta.get('og:image')), f'{path}: OG image missing')
            for image in page.images:
                check('alt' in image and 'width' in image and 'height' in image, f'{path}: image accessibility/dimensions missing')
            for ref in page.refs:
                target = urlsplit(urljoin(url, ref))
                if target.scheme != 'https' or target.netloc != urlsplit(ORIGIN).netloc: continue
                linked.add(target.path)
            lines.append(f'- OK `{path}` — {page.title}')
        check(len(set(titles)) == len(titles), 'Duplicate page titles')
        check(len(set(descriptions)) == len(descriptions), 'Duplicate descriptions')
        for path in linked:
            if path not in pages:
                data = read(path)
                check(bool(data), f'{path}: empty asset')
                if path.startswith('/assets/'):
                    check(len(data) < 300_000, f'{path}: exceeds 300KB asset budget')
        for path, page in pages.items():
            for ref in page.refs:
                t = urlsplit(urljoin(ORIGIN + path, ref))
                if t.netloc == urlsplit(ORIGIN).netloc and t.fragment and t.path in pages:
                    check(t.fragment in pages[t.path].ids, f'{path}: broken anchor {ref}')
        if args.live:
            class NoRedirect(HTTPRedirectHandler):
                def redirect_request(self, *unused): return None
            try:
                build_opener(NoRedirect).open(ORIGIN + '/index.html', timeout=25)
                check(False, '/index.html must redirect to canonical homepage')
            except HTTPError as response:
                check(response.code == 301 and response.headers.get('Location') == ORIGIN + '/', '/index.html redirect mismatch')
            try:
                urlopen(ORIGIN + '/seo-health-nonexistent.html', timeout=25)
                check(False, 'Missing pages return 200 (soft 404)')
            except HTTPError as response:
                check(response.code == 404, 'Missing page does not return 404')
    except (OSError, ValueError, ET.ParseError) as error:
        errors.append(f'Audit could not complete: {error}')
    result = '# お出かけ手帳 SEO技術監査\n\n' + ('公開サイト' if args.live else 'ローカルソース') + '\n\n' + '\n'.join(lines)
    result += '\n\n' + ('## 問題\n' + '\n'.join('- ' + x for x in errors) if errors else '問題は見つかりませんでした。')
    result += '\n\n検索順位・インデックス登録・Core Web Vitalsの実測値は、この監査では判定しません。Search Consoleで確認します。\n'
    print(result)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(result)
    return bool(errors)


if __name__ == '__main__':
    sys.exit(main())
