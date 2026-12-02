# longbox

Manages a comic library kept as plain folders: organize, index, search, Lists and sync.

A library is a folder of comic files (`.cbz .cbr .cb7 .cbt .cba .pdf .epub`) and their `ComicInfo.xml`, which are the truth, plus Longbox's own state as YAML beside them: `_longbox.yml` and `_longbox/`. The index is derived and can always be rebuilt. The format is shared with [Longbox.swift](https://github.com/veganstraightedge/Longbox.swift), so either can open a library the other wrote. See [doc/library-format.md](doc/library-format.md).

It builds on [comicinfo](https://github.com/veganstraightedge/comicinfo) for `ComicInfo.xml` and file names, and [comicbook](https://github.com/veganstraightedge/comicbook) for reading archives.

## Installation

```ruby
gem 'longbox'
```

## Development

```sh
script/bootstrap
script/test
script/console
```

## License

MIT. See [LICENSE.md](LICENSE.md).
