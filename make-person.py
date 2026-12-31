"""Build a personal page from index.html with the name fixed.
Usage: make-person.py <word> <opening name> <first name> <output file>"""
import json, re, sys

word, formal, name, out = sys.argv[1:]
assert re.fullmatch(r"[A-Za-z0-9_-]{1,40}", word) and all(0 < len(n) <= 40 and "<" not in n for n in (formal, name))
html = open("index.html", encoding="utf-8").read()


def swap(pattern, new):
    global html
    html, n = re.subn(pattern, lambda _: new, html, flags=re.S)
    assert n == 1, pattern


swap(r'const formal="";', "const formal=" + json.dumps(formal) + ";")
swap(r'state\.name="";', "state.name=" + json.dumps(name) + ";")
swap(r"const word=\(new URLSearchParams[^\n]*", "const word=" + json.dumps(word) + ";")
open(out, "w", encoding="utf-8").write(html)
