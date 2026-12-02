# Longbox library format

The one spec that the `longbox` gem (Ruby) and `LongboxKit` (Swift) both implement, so either can open a library the other wrote. Plan and rationale: `PLAN_LONGBOX.md`.

Everything here is plain files. Comic files and their `ComicInfo.xml` are the truth; `_longbox.yml` and `_longbox/` hold Longbox's own state; the index is derived and can always be rebuilt.

## Library

A library has one **metadata root** (a folder holding `_longbox.yml` and `_longbox/`) and one or more **content roots** (folders holding comic files). In the simple case the metadata root is also the only content root.

```
<metadata root>/
  _longbox.yml
  _longbox/
    lists/<slug>.yml
    smart-lists/<slug>.yml
    favorites.yml
    progress/<series-slug>.yml
    pending/<uuid>.yml
<content root>/
  _longbox-content.yml          # marker (only written when the content root isn't the metadata root)
  _longbox-backup/              # copy of _longbox.yml and _longbox/ (same condition)
  Inbox/                        # unsorted comics
  Publishers/<Publisher>/<Series folder>/<file>
```

Any other folder in a content root is scanned too. Hidden files and folders (leading `.`), `_longbox*` and `Scripts/` are skipped.

### Comic files

Extensions, case-insensitive: `cbz cbr cb7 cbt cba pdf epub`. Read with comicbook / ComicBook.swift. Writes (ComicInfo.xml changes) go to `.cbz`, `.cb7`, `.cbt` only; any other format is converted to `.cbz` first, and the original moves to the Trash (fallback: `_longbox/originals/`).

## `_longbox.yml`

YAML mapping. Unknown keys are preserved on write. `updated` is restamped on every write. Times are ISO 8601 UTC strings (`'2026-12-02T01:00:35Z'`).

| Key | Type | Default | Notes |
|---|---|---|---|
| `version` | integer | `1` | Bumped only with a migration |
| `created`, `updated` | time | now | Existing (from `init.rb`) |
| `id` | string (UUID, lowercase) | derived from the path (see below) | Library identity |
| `name` | string | metadata root folder name | |
| `organize` | boolean | `true` | Keep the library organized |
| `filename_template` | string | `'{series:sort} v{volume:2} {number:3} ({year})'` | comicinfo `FilenameTemplate` syntax |
| `content_roots` | list of `{id, path}` | `[{id: main, path: .}]` | `path` is absolute or relative to the metadata root |
| `inbox_root` | content root id | first content root | Where `Inbox/` lives |
| `publishers_root` | content root id | `inbox_root` | Where `Publishers/` lives |
| `publishers` | list of strings | `[]` | Existing: known publishers |
| `publisher_aliases` | map: canonical → list of aliases | `{}` | Existing |
| `tags` | list of strings | `[]` | Existing: junk to strip from filenames |
| `exceptions` | list of strings | `[]` | Existing: `tags` entries never to strip |
| `last_synced` | time | | Existing |
| `sync_destination` | path | | Existing, used by `sync.rb`. Read for migration, never removed |

**Migration on load** (in memory only): when `content_roots` is missing and `sync_destination` is set, content roots are `[{id: main, path: .}, {id: archive, path: <sync_destination>}]`, `inbox_root: main`, `publishers_root: archive`. **`sync_destination` is never removed** (the user's `sync.rb` still reads it).

**Opening, scanning, searching and reading never write `_longbox.yml`.** It's written only by an explicit change to the library's settings (`init`, `config`, adding a content root, publishers learned by organize, `sync` stamping `last_synced`). The migrated keys are written only then.

**Library id when `id` is missing:** derived, not generated: the first 32 hex characters of the SHA-256 of the metadata root's absolute, standardized path, formatted as a lowercase UUID (8-4-4-4-12). It's used for the index location, and it's the value written as `id` on the first write, so the id never changes.

## Content root marker: `_longbox-content.yml`

```yaml
library_id: 7c0e…
root_id: archive
created: '2026-12-02T09:00:00Z'
```

When a content root other than the metadata root is reachable during a scan, Longbox writes the marker if missing and refreshes `_longbox-backup/` (a copy of `_longbox.yml` and `_longbox/`).

## Issue references

Lists, favorites, progress and pending entries point at an issue with a **reference**: a mapping with any of these keys (omit empty ones):

| Key | Meaning |
|---|---|
| `root` | content root id |
| `path` | path relative to that content root, `/`-separated |
| `size` | file size in bytes |
| `fingerprint` | see below |
| `metron` | Metron issue slug or id, from the issue's Web URL |
| `comic_vine` | Comic Vine issue id (the number after `4000-`) |
| `gcd` | Grand Comics Database issue id |

**Resolving**, best match first: any metadata id equal → `fingerprint` and `size` equal → `root` + `path` equal. No match = missing (kept, shown as missing).

**Fingerprint**: lowercase hex SHA-256 of the file's first 65,536 bytes followed by its last 65,536 bytes; for a file of 131,072 bytes or fewer, of the whole file.

**Metadata ids** come from the issue's `Web` field(s):
- `metron.cloud/issue/<slug>/` → `metron: <slug>`
- `comicvine.gamespot.com/…/4000-<id>/` → `comic_vine: <id>`
- `comics.org/issue/<id>/` → `gcd: <id>`

## `_longbox/lists/<slug>.yml` (Lists)

```yaml
name: Summer Reading
created: '…'
updated: '…'
items:
  - {root: archive, path: Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz, size: 123, fingerprint: ab…}
```

Order matters. The same issue may appear more than once.

## `_longbox/smart-lists/<slug>.yml`

```yaml
name: Unread Image
query: 'publisher:Image read:no'
created: '…'
updated: '…'
```

## `_longbox/favorites.yml`

```yaml
items: [<reference>, …]
```

## `_longbox/progress/<series-slug>.yml`

```yaml
issues:
  - {ref: <reference>, page: 12, pages: 24, read: false, updated: '…'}
```

`page` is 1-based, last page viewed. `read` becomes true on reaching the last page or when marked.

## `_longbox/pending/<uuid>.yml`

Edits and moves queued while a content root is unreachable.

```yaml
created: '…'
ref: <reference>
kind: edit            # edit | move
changes:              # edit: ComicInfo.xml element names → new values ("" clears)
  Series: Saga
  Number: '1'
destination: {root: archive, path: Publishers/…}   # move
```

Applied in `created` order when the root is reachable. If the file's fingerprint no longer matches `ref`, the entry is a conflict: it's kept and reported, never applied.

## Slugs

Used for list and progress file names. Unicode NFKD → drop combining marks → lowercase → every run of characters outside `a-z0-9` becomes `-` → trim `-`. Empty → `untitled`. A clash gets `-2`, `-3`, ….

## Issue details

For each comic file, in order of preference:

| Field | From |
|---|---|
| everything ComicInfo has | `ComicInfo.xml` inside the archive |
| series, volume, number, year | comicinfo filename parsing of the file name |
| series | the series folder (`Publishers/<P>/<Series folder>/`), with its trailing ` (yyyy)` and ` v##` removed |
| publisher | the publisher folder, then a `[Publisher]` in the file name |

`metadata_source` records `comicinfo` or `filename`.

## Organizing

When `organize` is true, `longbox organize` (and import/edit in the app) puts each issue at:

```
<publishers_root>/Publishers/<Publisher>/<Series folder>/<file name>.<ext>
```

- **file name**: `filename_template` filled from the issue. An issue with no series isn't moved.
- **Series folder**: the file name with the issue number token removed: `{series:sort} v{volume:2} ({year of the first issue in that series and volume})`, empty decoration dropped.
- **Publisher**: the issue's publisher, canonicalized through `publisher_aliases`; an issue with no publisher stays in `Inbox/` (grouped into its series folder there).
- A destination that already exists is skipped and reported, never overwritten.
- Moves into an unreachable root are queued as `pending` `move` entries.
- `--dry-run` prints the moves without making them.

## Index (derived)

SQLite 3 with FTS5. Location:
- CLIs: `$XDG_DATA_HOME/longbox/<library id>/index.sqlite3` (default `~/.local/share/longbox/…`)
- App: `Application Support/<bundle id>/<library id>/index.sqlite3`

Covers: `covers/<fingerprint>.jpg` beside the index, longest side 600 px.

```sql
CREATE TABLE roots (id TEXT PRIMARY KEY, path TEXT NOT NULL, last_scanned TEXT);
CREATE TABLE issues (
  id INTEGER PRIMARY KEY,
  root TEXT NOT NULL, path TEXT NOT NULL,
  size INTEGER NOT NULL, mtime REAL NOT NULL, fingerprint TEXT NOT NULL, format TEXT NOT NULL,
  metadata_source TEXT NOT NULL,
  series TEXT, number TEXT, volume INTEGER, year INTEGER, month INTEGER, title TEXT,
  publisher TEXT, imprint TEXT, writer TEXT, penciller TEXT, inker TEXT, colorist TEXT, letterer TEXT,
  cover_artist TEXT, editor TEXT, summary TEXT, genre TEXT, tags TEXT, characters TEXT, teams TEXT,
  story_arc TEXT, web TEXT, page_count INTEGER, manga TEXT, age_rating TEXT,
  metron TEXT, comic_vine TEXT, gcd TEXT,
  UNIQUE (root, path)
);
CREATE VIRTUAL TABLE issues_fts USING fts5(
  series, title, publisher, writer, penciller, inker, colorist, cover_artist, summary,
  characters, teams, story_arc, genre, tags, path,
  content='issues', content_rowid='id'
);
```

A scan updates only files whose `size` or `mtime` changed, removes rows for files gone from **reachable** roots, and never touches rows of unreachable roots (that's what makes offline browsing work).

## Search query syntax

Space-separated terms, all must match. `field:value` or `field:"quoted value"`; a bare term is full-text over every FTS column.

Fields: `series title publisher imprint writer artist` (penciller, inker, colorist, cover artist) `character team arc genre tag year number volume format path` and `read:yes|no` (from progress), `missing:metadata` (`metadata_source = filename`).

Text fields match case-insensitively as substrings; `year number volume` match exactly. Results sort by publisher, series, volume, number (natural order), path.

## Clarifications (resolved while building)

- Hidden entries, `_longbox*` and `Scripts/` are skipped at **any depth** of a content root.
- `issues.format` is the file extension (`cbz`), not ComicInfo's `Format` element.
- `issues_fts` is kept in step with `issues` by triggers (insert/update/delete).
- Issue details: each field is filled independently, in order of preference. `metadata_source` is `comicinfo` whenever a ComicInfo.xml was read.
- Series folder year: the earliest year among indexed issues with the exact same series and volume.
- Search: an unknown field is an error; a bare word is an FTS prefix match; `number:` is an exact text match; missing values sort first.
- `_longbox.yml` writes the loaded keys plus `version`, `created`, `updated`, `id`; defaults are not written out.
- Sync: the metadata root's content goes to `<destination>/`; other content roots go to `<destination>/<root id>/`. The copy keeps the library id.
- Pending: one entry per issue and kind (a second edit merges, a second move replaces the destination). An existing destination is a conflict. Applied oldest first, ties by id. An issue that can't be found is a `missing` conflict. `pending apply --force ID` skips only the "changed since queued" check; a taken destination is never overwritten and a missing issue can't be forced.
- Exact match: `field:=value` or `field:="quoted value"` matches the whole value ignoring ASCII case; `field:=""` finds issues with no value; `artist:=` matches any of its four columns; for `year`/`volume`/`number` it's the same as `field:`; `read:=`/`missing:=` read as `read:`/`missing:`.
- Index column `added REAL` (after `mtime`): the time the file was first seen, kept across changes, moves, renames and Longbox edits. An older index gets it on open, filled from `mtime`. Recently Added sorts by `added` (newest first), then path.
- Duplicates by fingerprint (serving, resolving a file): the first copy by root and path whose file is reachable, else the first.
- Every finished scan removes cover thumbnails of files gone from reachable roots (even with `--no-covers`); covers of issues on unreachable roots are kept. A cancelled scan removes nothing.
- Scans commit in batches of 200 files.
- The index opens in WAL journal mode with a 5-second busy timeout, so a server's reads don't fail while a scan commits.
- Search terms: a word is a field term only when the text before its first colon is ASCII letters (`12:30` is plain text). Each bare word is its own FTS prefix term (all must match). Field text matches use `LIKE` substrings with `%`/`_` escaped. `read:` takes only `yes|no`, `missing:` only `metadata`; anything else is an error.
- Series from a series folder is used as written (`Sandman, The`), minus trailing ` (yyyy)` and ` v##`.
- `issues.tags` holds the file name's `@Tags` (e.g. `@Adult`), space-separated.
- Editing ComicInfo.xml preserves elements the library doesn't model; changed elements are edited in place, new ones appended.
- Organize keeps the file's extension; a destination already indexed or already planned in the same run is taken (skipped, reported); an issue whose root is offline is skipped and reported; folders left empty by a move are removed.
- Clean: names that would clash are all left alone and reported.
- Sync copies a file when it's missing at the destination or its size or modification time (ms) differs, and copies the modification time. `last_synced` is stamped before copying. In the copy's `_longbox.yml` the metadata root is `.` and each other root is `<root id>`. A destination inside the library is refused.

## CLI (both `longbox` executables)

```
longbox init [PATH]
longbox scan
longbox search QUERY…
longbox publishers | series | issues [QUERY…]
longbox lists [new NAME | show NAME | add NAME FILE… | remove NAME INDEX | move NAME FROM TO | delete NAME]
longbox organize [--dry-run]
longbox import FILE… [--move]
longbox clean [--dry-run]              # issues.rb filename cleaning in Inbox/
longbox doctor
longbox pending [apply]
longbox sync DESTINATION
longbox config [KEY [add|remove VALUE…]]
longbox version
```

Global option `--library PATH` (default: the current directory if it holds `_longbox.yml`, else `$LONGBOX_LIBRARY`, else `~/Movies/Longbox`).

## Interop: ComicRack reading lists (`.cbl`)

Not part of the library format: Lists are imported from and exported to ComicRack's reading list files, which the community shares widely (e.g. DieselTech/CBL-ReadingLists on GitHub). As those files are written:

```xml
<?xml version="1.0" encoding="utf-8"?>
<ReadingList xmlns:xsd="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
<Name>[DC Comics] Lightning Saga (WEB-CBRO)</Name>
<NumIssues>6</NumIssues>
<Books>
<Book Series="Justice League of America" Number="8" Volume="2006" Year="2007">
<Database Name="cv" Series="18127" Issue="108582" />
</Book>
</Books>
<Matchers />
</ReadingList>
```

- `Volume` is the year the series began (as Comic Vine names volumes), not a volume number; `Year` is the issue's cover year.
- `Database` is optional, one per site: `Name="cv"` (Comic Vine) with the issue id in `Issue` (and the volume id in `Series`). ComicRack itself also writes an `<Id>` GUID per book, which is its own and isn't used.
- **Import** (`longbox lists import FILE.cbl [--name NAME]`): a List named as `<Name>` (or `--name`), one item per book in order. A book is found by a database id (`cv` → `comic_vine`, `gcd`, `metron`), else by series (ignoring case) and number (ignoring leading zeros), preferring an issue of the same `Year`, then one whose volume or series start year is `Volume`. A book not found is kept as a missing reference: its ids, and `<Series> #<Number> (<Year>)` as its `path`, with no `root`.
- **Export** (`longbox lists export NAME FILE.cbl`): each item that resolves, as a `Book` with `Series`, `Number`, `Volume` (the earliest year of its series and volume in the index) and `Year`, and a `Database` element for each id it has (`cv`, `gcd`, `metron`, `Issue` only). Missing items are left out and counted.
