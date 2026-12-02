require 'comicbook_source'
require 'comicbook_source/opds'
require 'tmpdir'
require 'uri'

module Longbox
  # The remote comic sources a library knows, in _longbox/sources.yml, to search and download from
  # into the Inbox: folders (comicbook_source's FolderSource) and OPDS catalogs
  # (comicbook_source-opds). No secrets are kept there: an OPDS catalog's username and password
  # come from the credentials file, by the source's name.
  #
  #   sources:
  #   - name: Shop
  #     kind: folder
  #     root: /Volumes/Shop/Comics
  #   - name: Friend's Longbox
  #     kind: opds
  #     url: https://comics.example/opds
  class Sources
    FILENAME = 'sources.yml'.freeze
    FOLDER   = 'folder'.freeze
    OPDS     = 'opds'.freeze

    FOLDER_PAGE_SIZE = 100

    Source = Data.define :name, :kind, :location, :adapter

    # A search result: the source's name and its ComicBookSource::Item
    Found = Data.define :source, :item

    # page_size: how many groups and items a folder source lists a page (OPDS catalogs page themselves)
    def initialize library:, credentials: Credentials.new, page_size: FOLDER_PAGE_SIZE
      @library     = library
      @credentials = credentials
      @page_size   = page_size
      @file        = YamlFile.new library.state_path(FILENAME)
    end

    def all
      entries.map { source_from it }
    end

    def find name
      all.find { it.name.casecmp? name } || raise(Error, "No source named #{name}")
    end

    # A folder source with a root, or an OPDS source with a url
    def add name:, kind:, root: nil, url: nil
      raise Error, "There's already a source named #{name}" if all.any? { it.name.casecmp? name }

      entry = case kind
              when FOLDER then { 'name' => name, 'kind' => kind, 'root' => root }
              when OPDS   then { 'name' => name, 'kind' => kind, 'url' => web_url(url) }
              else
                raise Error, "Unknown source kind: #{kind}"
              end

      data = file.read
      data['sources'] = entries + [entry]
      file.write data
    end

    # Removes the source with this name, ignoring case
    def remove name
      source = find name
      data   = file.read
      data['sources'] = entries.reject { it['name'] == source.name }
      file.write data
    end

    # A page of a source's groups, then items: its top level, or a group's by its id, from cursor
    def browse name, group_id: nil, cursor: nil
      source = find name
      group  = group_id && ComicBookSource::Group.new(id: group_id, title: group_id)

      source.adapter.browse group, cursor:
    rescue ComicBookSource::Error => e
      raise Error, e.message
    end

    # Every source's matches, a first page from each
    def search query
      all.flat_map do |source|
        source.adapter.search(query).items.map { Found.new(source: source.name, item: it) }
      end
    rescue ComicBookSource::Error => e
      raise Error, e.message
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

    attr_reader :library, :credentials, :file, :page_size

    def entries = file.read['sources'] || []

    def web_url url
      scheme = URI.parse(url.to_s).scheme
      raise Error, "An OPDS source's URL is http or https: #{url}" unless %w[http https].include? scheme

      url.to_s
    rescue URI::InvalidURIError
      raise Error, "An OPDS source's URL is http or https: #{url}"
    end

    def source_from entry
      name = entry['name']

      case entry['kind']
      when FOLDER then folder_source name, entry['root']
      when OPDS   then opds_source name, entry['url']
      else
        raise Error, "Unknown source kind: #{entry['kind']}"
      end
    end

    def folder_source name, root
      location = File.expand_path root.to_s, library.path

      adapter  = ComicBookSource::FolderSource.new(root: location, name:, page_size:)

      Source.new adapter:, kind: FOLDER, location:, name:
    end

    def opds_source name, url
      login   = credentials.source_login(name) || {}
      adapter = ComicBookSource::OPDS.new catalog_url: url,
                                          name:        name,
                                          password:    login[:password],
                                          user_agent:  USER_AGENT,
                                          username:    login[:username]

      Source.new adapter:, kind: OPDS, location: url, name:
    end
  end
end
