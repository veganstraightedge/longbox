require 'comicbook_source'
require 'tmpdir'

module Longbox
  # The remote comic sources a library knows, in _longbox/sources.yml (no secrets), to search and
  # download from into the Inbox. Only folders (comicbook_source's FolderSource) for now.
  #
  #   sources:
  #   - name: Shop
  #     kind: folder
  #     root: /Volumes/Shop/Comics
  class Sources
    FILENAME = 'sources.yml'.freeze
    FOLDER   = 'folder'.freeze

    Source = Data.define :name, :kind, :location, :adapter

    # A search result: the source's name and its ComicBookSource::Item
    Found = Data.define :source, :item

    def initialize library:
      @library = library
      @file    = YamlFile.new library.state_path(FILENAME)
    end

    def all
      entries.map { source_from it }
    end

    def find name
      all.find { it.name.casecmp? name } || raise(Error, "No source named #{name}")
    end

    def add name:, kind:, root:
      raise Error, "Unknown source kind: #{kind}" unless kind == FOLDER
      raise Error, "There's already a source named #{name}" if all.any? { it.name.casecmp? name }

      data = file.read
      data['sources'] = entries + [{ 'name' => name, 'kind' => kind, 'root' => root }]
      file.write data
    end

    # Every source's matches, a first page from each
    def search query
      all.flat_map do |source|
        source.adapter.search(query).items.map { Found.new(source: source.name, item: it) }
      end
    end

    # Downloads items by their ids into a temporary folder, then imports them (see Importer)
    def download name, item_ids
      source = find name

      Dir.mktmpdir 'longbox' do |temporary|
        paths = item_ids.map do |id|
          item = ComicBookSource::Item.new id:, title: File.basename(id, '.*')
          source.adapter.download item, to: temporary
        end

        Importer.new(library:).import paths, move: true
      end
    rescue ComicBookSource::Error => e
      raise Error, e.message
    end

    private

    attr_reader :library, :file

    def entries = file.read['sources'] || []

    def source_from entry
      kind = entry['kind']
      raise Error, "Unknown source kind: #{kind}" unless kind == FOLDER

      root = File.expand_path entry['root'].to_s, library.path

      Source.new adapter: ComicBookSource::FolderSource.new(root:, name: entry['name']), kind:, location: root,
                 name: entry['name']
    end
  end
end
