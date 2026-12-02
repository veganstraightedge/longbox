# TODO

## TODO

- Point the Gemfile back at a released comicinfo once `FilenameCleaner` and the new template tokens ship, and require that version in the gemspec
- Cover thumbnails: `covers/<fingerprint>.jpg` beside the index, longest side 600 px
- Notice an unplugged drive coming back (the app's job; the CLI rescans on `scan`)
- `metadata fetch|apply`, `covers fetch`, `sources`, `serve` (later phases of the plan)
- Learn a series' publisher from existing `Publishers/` folders when organizing an issue with none, as `auto_publishers.rb` did
- `doctor` opens every archive to find unreadable ones; that will be slow on a 46k-issue library. Consider a flag, or caching results by fingerprint
- Read EPUB and `.cba` (needs comicbook support)

## Decisions to review

- `.DS_Store` is in `.gitignore`, since commits stage with `git add .`
- `_longbox.yml` is written with only the keys it was read with, plus `version`, `created`, `updated` and `id` (and anything changed). Defaults such as `organize` and `filename_template` aren't written out, so a library keeps following the defaults until someone sets them
- The FTS5 table is kept in step with `issues` by SQLite triggers in the index (the format lists the tables, not how they're kept in step)
- The index's `format` column is the file's extension, lowercased, without the dot (`cbz`), not ComicInfo's `Format` element. `format:` in search matches it
- `tags` in the index is always empty for now: comicinfo's `Issue` doesn't read a `<Tags>` element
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
- Pending moves conflict (kept) when the destination exists; a missing comic is a conflict too
- ComicInfo.xml edits are made on the XML (Nokogiri), so elements comicinfo doesn't know survive; a new element is appended at the end, not in schema order
- `.cb7` and `.cbt` are edited by extracting and archiving again (via comicbook); `.cbz` the same way, for one code path
- The original of a converted comic goes to `~/.Trash` when it exists and is writable, else `_longbox/originals/`
- Organizer: the series folder's year is the earliest year among indexed issues with the same series and volume (exactly as indexed). The file keeps its extension, lowercased. Folders it empties are removed, up to `Inbox/` and `Publishers/`. `/` and `:` in a publisher become `-`
- Organizer refuses to run when `organize` is off. `longbox organize` scans first
- Import converts `.cbr` to `.cbz` on the way in (RAR can't be written); `.pdf`, `.epub`, `.cb7` and `.cbt` come in as they are. With `--move`, a converted original goes to the Trash
- `clean` cleans every comic in `Inbox/`, including in folders, and skips (doesn't overwrite) names that are taken or that several files would get, unlike `issues.rb`
- Sync: the metadata root goes to the destination, and each other content root to `<destination>/<root id>/`; the copy's `_longbox.yml` lists those paths and keeps the library's id. Unreachable roots are skipped and reported. A file is copied when missing or when its size or modified time differ (modified times are preserved). A destination inside the library is refused
- CLI: `config KEY VALUE` sets `organize`, `filename_template`, `name`, `inbox_root` and `publishers_root`, beyond the format's `config [KEY [add|remove VALUE…]]`. `config publisher_aliases add CANONICAL ALIAS` / `remove ALIAS` follow `config.rb`
- CLI output: issue paths, prefixed with the root id when the library has several roots, and marked `(offline)` when the root is unreachable
- Thor adds a `longbox tree` command of its own (it prints Thor's command tree), and `longbox help`
