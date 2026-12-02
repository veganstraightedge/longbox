# TODO

## TODO

- Point the Gemfile back at a released comicinfo once `FilenameCleaner` and the new template tokens ship, and require that version in the gemspec
- Point the Gemfile back at a released comicbook_source once the source protocol and `FolderSource` ship
- Point the Gemfile back at released comicbook (cover, page count and page reads, EPUB) and opds-feed once they ship
- Scale a page to a maximum width in comicbook (`IssueImages` uses ruby-vips directly for that, since `Thumbnail` limits the longest side)
- `covers fetch` (later phase of the plan)
- Point the Gemfile back at a released comicbook_source-opds once it ships
- OPDS server: more facets (format, publisher); per-issue entry documents
- Notice an unplugged drive coming back (the app's job; the CLI rescans on `scan`)
- Read `.cba` (needs comicbook support); EPUB comes with comicbook's `longbox-reads` branch

## Decisions to review

- `.DS_Store` is in `.gitignore`, since commits stage with `git add .`
- `_longbox.yml` is written with only the keys it was read with, plus `version`, `created`, `updated` and `id` (and anything changed). Defaults such as `organize` and `filename_template` aren't written out, so a library keeps following the defaults until someone sets them
- `_longbox.yml` is saved only by `init`, `config` changes and `sync` stamping `last_synced` (per the format; there's no command for adding a content root yet). Opening, scanning, searching, organizing, reading and serving never write it; specs check its bytes on a scripts-era library. The organizer doesn't add learned publishers to `publishers` (the format allows it; not done)
- A missing `id` is derived from `File.expand_path` of the metadata root (symlinks not resolved, matching Swift's standardized path), used for the index folder, and written on the first save. Moving or renaming a library folder that has no `id` written gives it a new id, so a new index
- The FTS5 table is kept in step with `issues` by SQLite triggers in the index (the format lists the tables, not how they're kept in step)
- The index's `format` column is the file's extension, lowercased, without the dot (`cbz`), not ComicInfo's `Format` element. `format:` in search matches it
- `tags` in the index is the file name's `@Tags` (per the format's clarifications): a `@` at the start of a word, up to whitespace
- File names are read with `FilenameCleaner#parse(clean(name))` and the library's rules, so a junk tag in `tags` doesn't end up in an issue's series
- Hidden entries, `_longbox*` and `Scripts` are skipped at any depth of a content root, not just its top level
- Rows of a content root no longer listed in `_longbox.yml` are left in the index
- The backup in a content root is replaced whole each time (so files removed from `_longbox/` go from the backup too)
- Search sorts publisher and series ignoring case, and puts a missing publisher, series, volume or number first
- A bare search word matches the start of a word (an FTS5 prefix query), so `hell` finds Hellboy
- `number:` matches the number text exactly (`number:1`, not `number:001`)
- Unknown search fields are an error rather than being searched as text
- `Catalog#series` groups by publisher, series and volume exactly as indexed, so `Saga` and `saga` are two series
- Resolving a reference with several metadata ids takes the first issue matching any of them
- An issue's progress file is the slug of its series name alone (no volume); an issue with no series goes in `untitled.yml`
- Once read, an issue stays read when it's opened again, until it's marked unread
- List and smart list names are unique, ignoring case. Lists are found by name (ignoring case) or by slug
- List, smart list, favorites, progress and pending files keep keys Longbox doesn't know, like `_longbox.yml`
- In the Ruby API, List item indexes are 0-based; the CLI's are 1-based
- Pending: one entry per issue and kind. Another edit of the same issue merges its changes into the entry; another move replaces its destination. After an entry is applied, later entries for the same issue are pointed at the changed file, so an edit then a move both apply
- Pending conflicts are kept and name their kind: `missing` (the issue can't be resolved, or its file is gone), `changed` (fingerprint differs) or `exists` (a move's destination)
- ComicInfo.xml edits are made on the XML (Nokogiri), so elements comicinfo doesn't know survive; a new element is appended at the end, not in schema order
- `.cb7` and `.cbt` are edited by extracting and archiving again (via comicbook); `.cbz` the same way, for one code path
- The original of a converted comic goes to `~/.Trash` when it exists and is writable, else `_longbox/originals/`
- Organizer: the series folder's year is the earliest year among indexed issues with the same series and volume (exactly as indexed). The file keeps its extension as written. A destination is taken when it exists, is indexed (even on an unplugged drive), or is planned for another issue in the same run. Folders it empties are removed, up to `Inbox/` and `Publishers/`. `/` and `:` in a publisher become `-`
- Organizer refuses to run when `organize` is off. `longbox organize` scans first
- Import converts `.cbr` to `.cbz` on the way in (RAR can't be written); `.pdf`, `.epub`, `.cb7` and `.cbt` come in as they are. With `--move`, a converted original goes to the Trash
- `clean` cleans every comic in `Inbox/`, including in folders, and skips (doesn't overwrite) names that are taken or that several files would get, unlike `issues.rb`
- Sync: the metadata root goes to the destination, and each other content root to `<destination>/<root id>/`; the copy's `_longbox.yml` lists those paths and keeps the library's id. Unreachable roots are skipped and reported. A file is copied when missing or when its size or modified time (to the millisecond) differ, and modified times are copied. `last_synced` is stamped before copying, so the copy has it. A destination inside the library is refused
- CLI: `config KEY VALUE` sets `organize`, `filename_template`, `name`, `inbox_root` and `publishers_root`, beyond the format's `config [KEY [add|remove VALUE…]]`. `config publisher_aliases add CANONICAL ALIAS` / `remove ALIAS` follow `config.rb`
- CLI output: issue paths, prefixed with the root id when the library has several roots, and marked `(offline)` when the root is unreachable
- Thor adds a `longbox tree` command of its own (it prints Thor's command tree), and `longbox help`
- Publisher learning (`PublisherLearner`), for an issue with no publisher when organizing: first the publisher folder already holding a series folder of the same name (ignoring case), learned from indexed paths so it works offline; then a known publisher or alias named in the file name as whole words (so "Image" doesn't match "Imagine"), longest names first. Unlike `auto_publishers.rb`, an unknown `[Bracketed]` name doesn't become a new publisher (FilenameCleaner already reads `[Publisher]` into the issue's publisher)
- `doctor` works from the index; only `--deep` opens archives, and without it the Unreadable section isn't shown
- Sources: `_longbox/sources.yml` is `sources: [{name, kind: folder, root}]` or `{name, kind: opds, url}`. A relative `root` is relative to the metadata root; `sources add --folder` writes it absolute. An OPDS URL must be http or https. An OPDS source's login is `sources: {<name>: {username, password}}` in `~/.config/longbox/credentials.yml` (mode 600), matched by exact name; without one it's asked anonymously. `Longbox::USER_AGENT` is sent to catalogs and metadata sources. Downloading by ITEM_ID gives the item the id's last path part as its title, which an OPDS download is named after only when its URL doesn't end in a comic file name; so Longbox's own file links now end in the file name. `sources browse` prints `group  <id>  <title>`, `item  <id>  <title>` and `next  <cursor>` lines (two spaces apart, since ids and titles have spaces); a GROUP_ID is given as the group's id, its title unknown. Folder sources list 100 a page; `remove` matches the name ignoring case. `sources search` searches every source (first page of each). `sources download SOURCE ITEM_ID…` downloads to a temporary folder, then imports (so `.cbr` is converted and the library organized) and removes the download
- Metadata: online sources are asked, and up to 5 matches per source fetched in full into comicinfo-local's cache; the matches shown come from the cache. GCD is always asked (no key needed); Metron and Comic Vine only with keys. `--offline` uses the cache only. Errors from a source become warnings on stderr
- Metadata apply fills blanks only (`with_blanks_filled_from`), never replacing a value the file has; it defaults to the best match. It goes through a pending edit, applied right away when the drive is reachable. For an issue on an unplugged drive, "blanks" are judged from the index's fields, so the queued edit may set fields the file already has
- ISSUE arguments: those that are files are issues by path; the rest are joined into one search query
- Credentials: environment variables win over the file; a credentials file readable by group or others is refused, with the `chmod 600` to run
- Serve: Puma 8.1 (latest; mature, threaded, plain Rack 3 apps) over Falcon, started through `Puma::Launcher` rather than rackup. Defaults to 127.0.0.1:8080 (8080: common, unprivileged, and Komga/Kavita use other ports). `serve` scans first
- Serve URLs: OPDS 1.2 under `/opds`, 2.0 under `/opds/v2`, issue resources (`file`, `cover`, `pages/<n>`) under `/opds/issues/<fingerprint>/` for both, so they last through rebuilding the index. Files sharing a fingerprint (the same comic twice) are served as the first by root and path. `/` redirects to `/opds`
- Serve feeds: 50 issues a page (`?page=N`); Recently Added is newest modified time first; publisher, series and search feeds use search order; a List keeps its order and leaves out missing items. Series are addressed by `?publisher=&series=&volume=` (blank for none). Publication ids are `urn:longbox:<fingerprint>`; titles are "Series #Number: Title", else the file name
- Serve links: acquisition is open-access, with MIME types `application/vnd.comicbook+zip`, `application/vnd.comicbook-rar`, `application/x-cb7`, `application/x-cbt`, `application/x-cba`, `application/pdf`, `application/epub+zip`. The cover link is both image and thumbnail, the saved 600 px cover. Page Streaming's type is `image/jpeg`, and every streamed page is a JPEG: a JPEG page needing no scaling is sent as stored, anything else re-encoded (quality 85), scaled to `width` when it's narrower than the page. Chosen over advertising `image/*`, since `image/jpeg` is what the PSE spec and readers expect. `pse:lastRead` is progress's 1-based page, `pse:lastReadDate` its updated time
- Serve progress: each GET of a streamed page records it in `_longbox/progress` (page = requested 0-based page + 1, pages = the archive's page count), which marks the issue read on its last page; HEAD requests don't. Readers prefetching pages ahead would move progress ahead too
- Serve facets: a "Read" facet group (All, Read, Unread) on every acquisition feed, `?read=yes|no`, kept in paging links and reset to page 1 when switched; read issues come from progress, resolved like `read:` in search
- Serve auth: HTTP Basic on every request when both a user and password are given (`--user`/`--password`, else `LONGBOX_USER`/`LONGBOX_PASSWORD`)
- In OPDS 1.2, an issue on an unreachable root (no acquisition or Page Streaming link) reads back in opds-feed as a navigation entry, since the reader decides by those links
- Covers are saved during scan for new or changed issues (not regenerated when one exists); a cover that can't be read is skipped
- ComicRack `.cbl`: fixtures are two real files from DieselTech/CBL-ReadingLists (commit bce45c1, saved 2026-12-02): "[DC Comics] Lightning Saga (WEB-CBRO)" and "[1994-1995] Extreme Sacrifice (Image Comics)(LoCG)". Their `Volume` is the series' start year, so export writes the earliest indexed year of the issue's series and volume there (not Longbox's volume number). A book not found becomes a reference with its ids and `<Series> #<Number> (<Year>)` as its `path` and no `root`, so it shows as missing and reads well; its series and number aren't otherwise kept, so export leaves missing items out. Book matching by series is exact, ignoring case only (no alias or "The" handling). ComicRack's own `<Id>` GUIDs are ignored on import and not written
