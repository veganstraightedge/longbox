# TODO

## TODO

- Organizer, import, clean, pending, doctor and sync
- CLI: `exe/longbox`
- Point the Gemfile back at a released comicinfo once `FilenameCleaner` and the new template tokens ship, and require that version in the gemspec

## Decisions to review

- `.DS_Store` is in `.gitignore`, since commits stage with `git add .`
- `_longbox.yml` is written with only the keys it was read with, plus `version`, `created`, `updated` and `id` (and anything changed). Defaults such as `organize` and `filename_template` aren't written out, so a library keeps following the defaults until someone sets them
- The FTS5 table is kept in step with `issues` by SQLite triggers in the index (the format lists the tables, not how they're kept in step)
- The index's `format` column is the file's extension, lowercased, without the dot (`cbz`), not ComicInfo's `Format` element. `format:` in search matches it
- `tags` in the index is always empty for now: comicinfo's `Issue` doesn't read a `<Tags>` element
- Hidden entries, `_longbox*` and `Scripts` are skipped at any depth of a content root, not just its top level
- Rows of a content root no longer listed in `_longbox.yml` are left in the index
- A content root's id is written into the marker as `root_id`; the backup is replaced whole each time (so files removed from `_longbox/` go from the backup too)
- Search sorts publisher and series ignoring case, and puts a missing publisher, series, volume or number first
- A bare search word matches the start of a word (an FTS5 prefix query), so `hell` finds Hellboy
- `number:` matches the number text exactly (`number:1`, not `number:001`)
- Unknown search fields are an error rather than being searched as text
- `Catalog#series` groups by publisher, series and volume exactly as indexed, so `Saga` and `saga` are two series
- Resolving a reference with several metadata ids takes the first issue matching any of them
- An issue's progress file is the slug of its series name alone (no volume); an issue with no series goes in `untitled.yml`
- Once read, an issue stays read when it's opened again, until it's marked unread
- List and smart list names are unique, ignoring case. Lists are found by name (ignoring case) or by slug
- List, smart list, favorites and progress files keep keys Longbox doesn't know, like `_longbox.yml`
- In the Ruby API, List item indexes are 0-based; the CLI's are 1-based
