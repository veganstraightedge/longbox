# longbox

Manages a comic library kept as plain folders: organize, index, search, Lists and sync.

A library is a folder of comic files (`.cbz .cbr .cb7 .cbt .cba .pdf .epub`) and their `ComicInfo.xml`, which are the truth, plus Longbox's own state as YAML beside them: `_longbox.yml` and `_longbox/`. The index is derived and can always be rebuilt. The format is shared with [Longbox.swift](https://github.com/veganstraightedge/Longbox.swift), so either can open a library the other wrote. See [doc/library-format.md](doc/library-format.md).

It builds on [comicinfo](https://github.com/veganstraightedge/comicinfo) for `ComicInfo.xml` and file names, and [comicbook](https://github.com/veganstraightedge/comicbook) for reading archives.

## Installation

```ruby
gem 'longbox'
```

## Usage

```sh
longbox init ~/Movies/Longbox
longbox scan [--no-covers]
longbox search publisher:Image writer:"Kelly Sue" read:no
longbox publishers | series | issues [QUERY…]
longbox lists [new NAME | show NAME | add NAME FILE… | remove NAME INDEX | move NAME FROM TO | delete NAME]
longbox lists import FILE.cbl [--name NAME] | export NAME FILE.cbl   # ComicRack reading lists
longbox organize [--dry-run]
longbox import FILE… [--move]
longbox clean [--dry-run]
longbox doctor [--deep]
longbox metadata fetch|apply ISSUE… [--match ID] [--offline]
longbox sources [list | search QUERY… | download SOURCE ITEM_ID…]
longbox serve [--bind 0.0.0.0] [--port 8080] [--user USER --password PASSWORD]
longbox pending [apply]
longbox sync /Volumes/Backup/Longbox
longbox watch ~/Downloads/Comics [--move] [--interval 30]
longbox in-progress
longbox config [KEY [add|remove VALUE…]]
longbox version
```

Every command takes `--library PATH`. Without it, the library is the current folder when it holds `_longbox.yml`, else `$LONGBOX_LIBRARY`, else `~/Movies/Longbox`.

The index lives in `$XDG_DATA_HOME/longbox/<library id>/index.sqlite3` (by default under `~/.local/share`). It's derived from the files, so deleting it only costs a rescan, and it keeps the issues of a content root whose drive is unplugged, so they can still be searched.

`metadata` looks issues up through [comicinfo-local](https://github.com/veganstraightedge/comicinfo-local)'s shared cache, asking Metron and Comic Vine when their keys are set (`METRON_TOKEN`, `COMIC_VINE_API_KEY`, or `metron_token` and `comic_vine_api_key` in `~/.config/longbox/credentials.yml`, mode 600) and the Grand Comics Database. `sources` downloads from the sources in `_longbox/sources.yml`, through [comicbook_source](https://github.com/veganstraightedge/comicbook_source).

`serve` serves the library to OPDS readers such as Panels and Chunky: OPDS 1.2 at `/opds` and OPDS 2.0 at `/opds/v2`, with search, covers and Page Streaming, through [opds-feed](https://github.com/veganstraightedge/opds-feed) on Puma. It listens on 127.0.0.1:8080 unless told otherwise; `--bind 0.0.0.0` serves the LAN, and `--user` and `--password` (or `LONGBOX_USER` and `LONGBOX_PASSWORD`) ask for HTTP Basic auth.

From Ruby:

```ruby
require 'longbox'

library = Longbox::Library.new path: '~/Movies/Longbox'
Longbox::Scanner.new(library:).scan

issues = Longbox::Search.new(library:).issues 'series:saga year:2012'
list   = Longbox::ReadingLists.new(library:).create 'Summer Reading'
list.add issues.first.reference
list.save

Longbox::Organizer.new(library:).organize dry_run: true
```

## Working with *arr apps

Longbox depends on no *arr app. To bring in what [Mylar3](https://github.com/mylar3/mylar3) or [Kapowarr](https://github.com/Casvt/Kapowarr) downloads, point their completed-download folder at `longbox watch`:

```sh
longbox watch /downloads/comics/complete --move
```

It looks every 30 seconds (`--interval`), and imports each comic file once its size is the same two looks running, so a download still being written isn't taken. Hidden files and partial downloads (`.part`, `.!qB`, `.tmp`, `.crdownload`) are skipped. Imported comics are organized into `Publishers/` like any import. Run it beside the *arr app, for example as a service on the same NAS.

Longbox's OPDS server (`longbox serve`) is there for anything that reads OPDS.

## Development

```sh
script/bootstrap
script/test
script/console
```

## License

MIT. See [LICENSE.md](LICENSE.md).
