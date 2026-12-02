# TODO

## TODO

- `_longbox.yml`: load and save, preserving unknown keys, with defaults and the `sync_destination` migration
- Content roots, reachability, the content root marker and backup
- Scan into the SQLite/FTS5 index, with issue details, fingerprints and metadata ids
- Search query parser and search; publishers, series and issues listings
- Lists, smart lists, favorites, progress, slugs, references and resolving them
- Organizer, import, clean, pending, doctor and sync
- CLI: `exe/longbox`

## Decisions to review

- `.DS_Store` is in `.gitignore`, since commits stage with `git add .`
