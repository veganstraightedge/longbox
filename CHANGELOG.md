# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Scripts (`script/bootstrap`, `setup`, `test`, `cibuild`, `console`, `update`), RuboCop with the performance, rake and RSpec plugins, Ruby 4.0.10 and its CI workflow
- `doc/library-format.md`: the library format the gem and Longbox.swift share
- `Longbox::Config`: a library's `_longbox.yml`, with the format's defaults for every key
- `Longbox::Config#save`: writes `_longbox.yml`, keeping keys it doesn't know, restamping `updated`, and writing the library's `id` the first time. Only explicit settings changes save: opening, scanning, searching, reading and serving never write `_longbox.yml`
- `Longbox::Config#id`: the `id` in `_longbox.yml`, or else one derived from the metadata root's path (the first 32 hex characters of its SHA-256, as a lowercase UUID), the same every time the library is opened
- `Longbox::Library`: a metadata root and its content roots (`Longbox::ContentRoot`), each with whether it's reachable
- `Longbox::Library#init`: writes `_longbox.yml` and makes `Inbox/` and `Publishers/`, learning publishers from folders already there
- `Longbox::Library#refresh_content_roots`: writes the `_longbox-content.yml` marker into each reachable content root other than the metadata root, and refreshes its `_longbox-backup/`
- `Longbox::Fingerprint`: the SHA-256 of a file's first and last 64 KiB, or of the whole file up to 128 KiB
- `Longbox::MetadataIds`: the Metron, Comic Vine and GCD issue ids in an issue's web links
- `Longbox::Slug`: a name made safe for a file name, numbered when it's taken
- `Longbox::FilenameDetails`: the series, volume, number, year and `[Publisher]` a file name gives, cleaned and read by comicinfo's `FilenameCleaner` with the library's rules (`Longbox::Library#filename_cleaner`: its `tags`, `exceptions`, `publishers` and `publisher_aliases`)
- `Longbox::Issue`: a comic file and its details, as the index keeps them
- `Longbox::IssueFile#issue`: reads a comic file's details from its `ComicInfo.xml`, filling blanks from its file name (series, volume, number, year) and folders (`Publishers/<Publisher>/<Series folder>/`), with its size, modified time, fingerprint, format and metadata ids
- `Longbox::Index`: the SQLite index of a library's issues, with the format's tables and an FTS5 table kept in step by triggers
- `Longbox::Library#index`: the library's index, in `longbox/<library id>/index.sqlite3` under `$XDG_DATA_HOME` (or `~/.local/share`)
- `Longbox::Scanner#scan`: brings the index up to date with each reachable content root, reading only files whose size or modified time changed, removing files that are gone, and leaving unreachable roots' issues alone. Skips hidden files and folders, `_longbox*` and `Scripts/`
- `Longbox::Query`: reads a search query's terms: `field:value`, `field:"quoted value"`, and bare words or "quoted words"
- `Longbox::Search#issues`: finds issues in the index with a query. Text fields match case-insensitively as substrings, `year`, `number` and `volume` exactly, `artist` any of penciller, inker, colorist and cover artist, `missing:metadata` issues read only from their file names, and bare words the start of a word in any full-text column. Sorted by publisher, series, volume, number (in natural order) and path
- `Longbox::Catalog`: the publishers (`Longbox::Publisher`) and series (`Longbox::Series`, by publisher, series and volume, with the year of the first issue) of some issues, with their issue counts
- `Longbox::Reference`: points at an issue with its root, path, size, fingerprint and metadata ids, read from and written to YAML without empty keys; `Longbox::Issue#reference` makes one
- `Longbox::Resolver#issue`: the indexed issue a reference points at, by a metadata id, then fingerprint and size, then root and path, or `nil` when it's missing
- `Longbox::ReadingLists` and `Longbox::ReadingList`: Lists in `_longbox/lists/<slug>.yml`: create (named by slug, numbered when taken), find by name or slug, add, remove and move items, save (keeping keys it doesn't know) and delete
- `Longbox::Favorites`: favorite issues in `_longbox/favorites.yml`
- `Longbox::Progress`: reading progress in `_longbox/progress/<series-slug>.yml`: the last page viewed, read on reaching the last page or when marked
- `Longbox::Reference#points_at?`: whether two references point at the same issue
- Search for `read:yes` and `read:no`, from reading progress
- `Longbox::SmartLists` and `Longbox::SmartList`: saved searches in `_longbox/smart-lists/<slug>.yml`, and the issues each matches
- `Longbox::ComicInfoEdit`: applies changes (element names to values, `""` removing one) to a `ComicInfo.xml`, keeping everything else in it
- `Longbox::ComicInfoWriter`: writes `ComicInfo.xml` changes into a `.cbz`, `.cb7` or `.cbt` in place, and converts any other format to `.cbz` first, moving the original aside
- `Longbox::Pending` and `Longbox::PendingEntry`: edits and moves queued in `_longbox/pending/<uuid>.yml`, one entry per issue and kind, applied oldest first once their roots are reachable, and kept as conflicts when the file changed since, is missing, or the destination exists
- `Longbox::Library#originals_folder`: the Trash, or `_longbox/originals/`
- `Longbox::PublisherNames#canonical`: a publisher's canonical name, through the library's `publishers` and `publisher_aliases`
- `Longbox::Organizer#organize`: moves each indexed issue to `Publishers/<Publisher>/<Series folder>/<file name>` in the publishers root (or `Inbox/<Series folder>/` with no publisher), with the file name from `filename_template`, the series folder named for the year of the series' first issue, and the publisher canonicalized. Skips issues with no series and destinations that exist, queues moves into unreachable roots, removes folders it empties, and with `dry_run:` only plans the moves
- An applied pending edit then organizes the issue for its new details
- `Longbox::InboxCleaner#clean`: cleans the names of the comics in `Inbox/` with comicinfo's `FilenameCleaner` and the library's rules, skipping names that are taken or that several files would get; `dry_run:` only plans the renames
- `Longbox::Importer#import`: copies (or with `move:`, moves) comic files into `Inbox/`, converting a `.cbr` to `.cbz` (`Longbox::CbzConverter`), then scans and, when the library is kept organized, organizes them. Skips names taken in the Inbox, missing files and files that aren't comics
- `Longbox::Doctor#report`: duplicates (same fingerprint and size), issues without `ComicInfo.xml`, files that aren't `.cbz`, archives that can't be read, and groups in Inbox file names to suggest for `tags`, as `tags.rb` did
- `Longbox::Sync#sync`: backs the whole library up to another folder, one way, adding and updating only: the metadata root to the destination and each other reachable content root to `<destination>/<root id>/`, so the copy is a library itself. Stamps `last_synced`
- `exe/longbox` (`Longbox::CLI`, on Thor): `init`, `scan`, `search`, `issues`, `publishers`, `series`, `lists` (`new`, `show`, `add`, `remove`, `move`, `delete`), `organize [--dry-run]`, `import [--move]`, `clean [--dry-run]`, `doctor`, `pending [apply]`, `sync`, `config` and `version`, with `--library PATH` (default: the current folder when it's a library, then `$LONGBOX_LIBRARY`, then `~/Movies/Longbox`)
- `Longbox::PublisherLearner`: the publisher of an issue with none, from a publisher folder already holding its series folder, or a publisher or alias named in its file name, as `auto_publishers.rb` did
- The organizer moves an issue with no publisher to the publisher `PublisherLearner` finds, instead of leaving it in the Inbox
- `longbox doctor` works from the index alone; `--deep` (`Doctor#report(deep: true)`) also opens every reachable archive to find unreadable ones
- `Longbox::Sources`: remote comic sources from `_longbox/sources.yml` (folders, through comicbook_source's `FolderSource`, for now): add, list, search every source, and download items by id into the library through `Importer`
- `longbox sources list | search QUERY… | download SOURCE ITEM_ID…`
- `Longbox::Credentials`: the Metron token and Comic Vine API key, from `METRON_TOKEN` and `COMIC_VINE_API_KEY`, or else `~/.config/longbox/credentials.yml`, refused unless only its owner can read it
- `Longbox::Pending#apply(only:)`: applies only some entries
- `Longbox::Metadata`: looks issues up through comicinfo-local, after asking each online source and saving what it answers, and applies a match by filling the issue's blanks through a pending edit (written now when the drive is reachable, or once it's back)
- `longbox metadata fetch|apply ISSUE… [--match ID] [--offline]`: issues by file or search query; Metron and Comic Vine when their keys are set, and the GCD, each saved into comicinfo-local's shared cache; `apply` fills blanks from the best match, or the one given
- A search word is a field term only when the text before its first colon is ASCII letters, so `12:30` is searched as text
- Field searches are `LIKE` substring matches, with `%` and `_` in the value matched literally
- An issue's `tags` are its file name's `@Tags`, such as `@Adult`, space-separated, so `tag:adult` finds them
- A pending conflict says why: `missing`, `changed` or `exists` (`Longbox::Pending::Result#conflict`)
- The organizer counts a destination as taken when the index already has an issue there, even on an unplugged drive
- Sync stamps `last_synced` before copying, and compares modified times to the millisecond
- `Longbox::ReferenceUpdater#moved`: points Lists, favorites and reading progress at an issue's new place
- Organizing, applying pending entries and cleaning Inbox names point Lists, favorites and progress at the issues they move
- `longbox smart-lists [new NAME QUERY… | show NAME | delete NAME]` and `longbox favorites [add FILE… | remove FILE…]`
- The organizer keeps a file's extension as written, rather than lowercasing it
- `Longbox::IssueImages`: an issue's cover (saved in `covers/<fingerprint>.jpg` beside the index, else comicbook's 600 px cover thumbnail), page count, and pages read one at a time, scaled down to a maximum width
- `Longbox::OPDSServer`: a plain Rack app serving the library as OPDS 1.2 (Atom, `/opds`) and OPDS 2.0 (JSON, `/opds/v2`) with opds-feed: a root navigation feed (Publishers, Series, Lists, Recently Added, Search), paged acquisition feeds for each publisher, series and List, recently added issues and searches in the library's query syntax, an OpenSearch description, file downloads with comic book MIME types, covers, and Page Streaming with the page count and last page read from progress, and pages scaled to `maxWidth`. Issues on an unreachable root are listed without acquisition or Page Streaming links. Optional HTTP Basic auth (`Longbox::OPDSCatalog`, `Longbox::OPDSPublication`)
- `longbox serve [--bind ADDRESS] [--port PORT] [--user USER --password PASSWORD]` (`Longbox::OPDSService`): scans, then serves the library on Puma, at 127.0.0.1:8080 unless told otherwise, with HTTP Basic auth when given a user and password (or `LONGBOX_USER` and `LONGBOX_PASSWORD`)
- Scanning saves each new or changed issue's cover beside the index as `covers/<fingerprint>.jpg`, 600 px on its longest side, so covers are served with the drive unplugged; `longbox scan --no-covers` (`Scanner.new(covers: false)`) skips them
- OPDS issue URLs use the file's fingerprint (`/opds/issues/<fingerprint>/…`), so they last through rebuilding the index; files sharing a fingerprint are served as the first by root and path
- Streamed pages are always JPEG, as their Page Streaming links say, and each one streamed is recorded as the issue's reading progress, marking it read on its last page
- A "Read" facet (All, Read, Unread) on every OPDS acquisition feed, from reading progress (`?read=yes|no`), kept when paging
- `Longbox::Credentials#source_login`: a comic source's username and password, from `sources: {<name>: {username, password}}` in the credentials file
- OPDS file links end in the file name (`/opds/issues/<fingerprint>/file/<file name>`), so clients name their downloads after it
- OPDS catalogs as comic sources (`kind: opds`, `url:` in `_longbox/sources.yml`), through comicbook_source-opds, signing in with the source's username and password from the credentials file
- `longbox sources add NAME --folder PATH | --opds URL`, `longbox sources remove NAME`, and `longbox sources browse NAME [GROUP_ID] [--cursor C]` (`Longbox::Sources#remove` and `#browse`): groups, then items, each with its id and title, then the next page's cursor
- `Longbox::ComicRackList`: ComicRack reading lists (`.cbl`) to and from Lists. Import finds each book by its database id (`cv`, `gcd`, `metron`), else series and number, preferring the same year or volume year, and keeps books it can't find as missing references, reported. Export writes each issue it can find as a Book with Series, Number, Volume (the year its series began), Year and database ids
- `longbox lists import FILE.cbl [--name NAME]` and `longbox lists export NAME FILE.cbl`, and an interop section on `.cbl` files in `doc/library-format.md`
- Files that are the same comic (the same fingerprint) resolve and serve as the first copy by root and path whose file is reachable, else the first (`Longbox::Resolver.new(index, library:)`, `#first_reachable`)
- Exact search terms: `field:=value` and `field:="quoted value"` match the whole value, ignoring ASCII case; `field:=` or `field:=""` finds issues with no value; `artist:=` matches any of its four columns; `year`, `volume` and `number` match as without `=`; `read:=` and `missing:=` read as `read:` and `missing:`
- The index keeps when each issue was added (`added`, after `mtime`): when its file was first seen, kept when it's saved again. An index made before gets the column on open, filled from `mtime`
- When an issue was added is kept across Longbox's moves and edits, and across another app renaming or moving a file within its root (matched by fingerprint and size). Recently Added sorts by it, newest first, then path
- Every scan removes the saved covers of files gone from reachable roots, even with `--no-covers`; covers of issues on unreachable roots are kept
- Scans commit to the index in batches of 200 files
- `longbox pending` shows each change's id, and `longbox pending apply --force ID` (`Pending#apply(force:)`) applies a change even though its file changed since it was queued; a taken destination is still never overwritten, and a missing issue can't be forced
- `Longbox::Progress#in_progress`: the issues being read, past page 1 and not read, most recently read first
- The index opens in WAL journal mode with a 5-second busy timeout, so a server's reads don't fail while a scan commits
- `Longbox::WatchFolder`: polls a folder (such as an *arr app's completed-download folder) and imports each comic file once its size is the same two polls running, skipping hidden files and partial downloads (`.part`, `.!qB`, `.tmp`, `.crdownload`)
- `longbox watch DIR [--move] [--interval SECONDS]` and `longbox in-progress`, and a "Working with *arr apps" section in the README
- A library from Longbox's scripts, with a `sync_destination`, reads as two content roots: `main` (the library folder, with `Inbox/`) and `archive` (the destination, with `Publishers/`). In memory only: `sync_destination` is never removed, since `sync.rb` still reads it

## [0.1.0] - 2026-01-14

- Initial release
