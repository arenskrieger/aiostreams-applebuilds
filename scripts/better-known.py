#!/usr/bin/env python3
"""Writes Shared/BetterKnown.swift: of the names that several titles share, the title that's clearly the best known.

    python3 scripts/better-known.py [folder]

How known a title is goes by how many Wikipedias and sister sites have a page on it, from Wikidata, which needs no key. It
takes some 10 minutes; with a folder, what's been downloaded is kept there and not asked for again. Run it before a release.
"""
import pathlib, re, sys, tempfile, time, unicodedata, urllib.parse, urllib.request

# At least this many times as many pages as the next, for a film and a show, for films alone and for shows alone, and this
# many at all.
TIMES, FILM_TIMES, SHOW_TIMES, LEAST = 3, 1.5, 2, 15
FILMS = "wd:Q11424 wd:Q202866 wd:Q29168811 wd:Q24862 wd:Q93204 wd:Q506240 wd:Q18011171 wd:Q20650540"
SHOWS = ["Q5398426", "Q1259759", "Q581714", "Q63952888", "Q117467246", "Q526877", "Q15416", "Q100269041"]
# Wikidata answers for a minute at most, so films are asked for a few years at a time.
YEARS = [1900, 1935, 1950, 1958, 1965, 1970, 1975, 1979, 1983, 1986, *range(1989, 2027, 2), 2028]
# A name that's the same in every language is under "mul" alone.
LABEL = """OPTIONAL{?f rdfs:label ?e. FILTER(LANG(?e)="en")} OPTIONAL{?f rdfs:label ?m. FILTER(LANG(?m)="mul")}
BIND(STR(COALESCE(?e,?m)) AS ?fl) FILTER(BOUND(?fl))"""


def ask(path, query):
    if not path.exists():
        for wait in (10, 30, 60, None):
            request = urllib.request.Request(
                "https://query.wikidata.org/sparql?" + urllib.parse.urlencode({"query": query}),
                headers={"Accept": "text/tab-separated-values", "User-Agent": "aiostreams-applebuilds/better-known"},
            )
            try:
                text = urllib.request.urlopen(request, timeout=90).read().decode()
                # An answer cut short ends in the error.
                if text.startswith("?") and "Exception" not in text:
                    path.write_text(text, encoding="utf-8")
                    break
            except OSError as error:
                print(path.name, error, file=sys.stderr)
            if wait is None:
                sys.exit(f"no answer for {path.name}")
            time.sleep(wait)
        time.sleep(1)
    for line in path.read_text(encoding="utf-8").split("\n")[1:]:
        cells = line.split("\t")
        if len(cells) > 3 and cells[3]:
            yield cells[0], cells[1].strip('"').replace('\\"', '"'), int(cells[2]), int(cells[3])


def key(name):
    """As FilmSeries.key: the words, without accents or a first "the"."""
    plain = "".join(c for c in unicodedata.normalize("NFD", name.lower()) if not unicodedata.combining(c))
    words = re.findall(r"[^\W_]+", re.sub("['’]", "", plain.replace("&", " and ")))
    return " ".join(words[1:] if words[:1] == ["the"] and len(words) > 1 else words)


def best(titles):
    known = {}
    for _, name, pages, _ in titles:
        if pages > known.get(key(name), ("", 0))[1]:
            known[key(name)] = (name, pages)
    return known


folder = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp())
folder.mkdir(parents=True, exist_ok=True)
films, shows = [], []
for start, end in zip(YEARS, YEARS[1:]):
    films += ask(folder / f"f_{start}.tsv", f"""SELECT ?f ?fl ?l (MIN(YEAR(?d)) AS ?y) WHERE {{ ?f wdt:P577 ?d.
FILTER(?d>="{start}-01-01T00:00:00Z"^^xsd:dateTime && ?d<"{end}-01-01T00:00:00Z"^^xsd:dateTime)
?f wikibase:sitelinks ?l. FILTER(?l>=8) VALUES ?t {{{FILMS}}} ?f wdt:P31 ?t. {LABEL} }} GROUP BY ?f ?fl ?l""")
for kind in SHOWS:
    shows += ask(folder / f"s_{kind}.tsv", f"""SELECT ?f ?fl ?l (MIN(YEAR(?d)) AS ?y) WHERE {{ ?f wdt:P31 wd:{kind};
wikibase:sitelinks ?l. FILTER(?l>=8) ?f wdt:P580|wdt:P577|wdt:P1191 ?d. {LABEL} }} GROUP BY ?f ?fl ?l""")



def clearest(titles, times):
    """The year of the best known of each name that several have. A film is in as many answers as it has years of release, and
    a show in one for each kind it is; the first year is its own."""
    versions = {}
    for title, name, pages, year in titles:
        same = versions.setdefault(key(name), {})
        same[title] = (pages, min(year, same.get(title, (0, year))[1]))
    for name, same in sorted(versions.items()):
        first, *rest = sorted(same.values(), reverse=True)
        if rest and first[0] >= LEAST and first[0] >= times * rest[0][0]:
            yield f"{name} {first[1]}"


years, show_years = list(clearest(films, FILM_TIMES)), list(clearest(shows, SHOW_TIMES))
films, shows = best(films), best(shows)
names = {"films": [], "shows": []}
for name in sorted(films.keys() & shows.keys()):
    film, show = films[name][1], shows[name][1]
    if max(film, show) >= LEAST and max(film, show) >= TIMES * min(film, show):
        names["films" if film > show else "shows"].append(name)
if len(names["films"]) < 100 or len(names["shows"]) < 20 or len(years) < 500 or len(show_years) < 40:
    sys.exit(f"too few names to be right: {len(names['films'])} films, {len(names['shows'])} shows, {len(years)} and {len(show_years)} years")

swift = pathlib.Path(__file__).resolve().parent.parent / "Shared" / "BetterKnown.swift"
swift.write_text(f'''// Written by scripts/better-known.py, from Wikidata (CC0). Don't edit it: run that instead.
import Foundation

/// Which of several titles of a name is clearly the best known, by its pages on the Wikipedias, as the servers don't say: of a
/// film and a show at least {TIMES} times over, so that Siri doesn't ask between Friends and a film of 1912, and of films alone
/// {FILM_TIMES} times, for Aladdin of 1992, and of shows alone {SHOW_TIMES} times, for The Office of 2005.
enum BetterKnown {{
    static func isShow(_ said: String) -> Bool {{ shows.contains(FilmSeries.key(said)) }}
    static func isFilm(_ said: String) -> Bool {{ films.contains(FilmSeries.key(said)) }}

    /// The year of the film.
    static func year(of said: String) -> Int? {{ years[FilmSeries.key(said)] }}
    /// The year of the show.
    static func showYear(of said: String) -> Int? {{ showYears[FilmSeries.key(said)] }}

    private static func names(_ list: String) -> Set<String> {{ Set(list.split(separator: "\\n").map {{ FilmSeries.key(String($0)) }}) }}

    private static let shows = names("""
    {chr(10).join(names["shows"]).replace(chr(10), chr(10) + "    ")}
    """)

    private static let films = names("""
    {chr(10).join(names["films"]).replace(chr(10), chr(10) + "    ")}
    """)

    private static func dated(_ list: String) -> [String: Int] {{
        var years: [String: Int] = [:]
        for line in list.split(separator: "\\n") {{ years[FilmSeries.key(String(line.dropLast(5)))] = Int(line.suffix(4)) }}
        return years
    }}

    private static let showYears = dated("""
    {chr(10).join(show_years).replace(chr(10), chr(10) + "    ")}
    """)

    private static let years = dated("""
    {chr(10).join(years).replace(chr(10), chr(10) + "    ")}
    """)
}}
''', encoding="utf-8")
print(f"{len(names['films'])} films, {len(names['shows'])} shows, {len(years)} films' years, {len(show_years)} shows' years")
