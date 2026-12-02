require 'erb'
require 'opds/feed'

module Longbox
  # A library's OPDS catalog, as opds-feed objects, for OPDS 1.2 (Atom, under /opds) or OPDS 2.0
  # (JSON, under /opds/v2).
  #
  # The root is a navigation feed: Publishers, Series, Lists, Recently Added, Search. Each
  # publisher, series, List, Recently Added and search result is an acquisition feed, a page of
  # PAGE_SIZE issues at a time. An issue on an unreachable root is listed without acquisition or
  # Page Streaming links.
  class OPDSCatalog
    ATOM_PREFIX = '/opds'.freeze
    JSON_PREFIX = '/opds/v2'.freeze
    ISSUES      = '/opds/issues'.freeze
    PAGE_SIZE   = 50

    MEDIA_TYPES = {
      '.cb7'  => 'application/x-cb7',
      '.cba'  => 'application/x-cba',
      '.cbr'  => 'application/vnd.comicbook-rar',
      '.cbt'  => 'application/x-cbt',
      '.cbz'  => 'application/vnd.comicbook+zip',
      '.epub' => 'application/epub+zip',
      '.pdf'  => 'application/pdf'
    }.freeze

    READ_FACETS = [['All', nil], %w[Read yes], %w[Unread no]].freeze

    # feed_format is :atom or :json. read ("yes" or "no") limits acquisition feeds to read or
    # unread issues, from reading progress.
    def initialize library:, feed_format:, read: nil
      @library     = library
      @feed_format = feed_format
      @read        = %w[yes no].include?(read) ? read : nil
    end

    def prefix = feed_format == :json ? JSON_PREFIX : ATOM_PREFIX

    def root
      navigation_feed title: library.name, path: '', links: [search_link], entries: [
        navigation_link('Publishers', '/publishers', kind: :navigation),
        navigation_link('Series', '/series', kind: :navigation),
        navigation_link('Lists', '/lists', kind: :navigation),
        navigation_link('Recently Added', '/recent', kind: :acquisition),
        navigation_link('Search', '/search', kind: :acquisition)
      ]
    end

    def publishers
      entries = catalog.publishers.map do |publisher|
        name = publisher.name.to_s
        navigation_link "#{publisher.name || '(no publisher)'} (#{publisher.issue_count})",
                        "/publishers/#{escape name}", kind: :acquisition
      end

      navigation_feed title: 'Publishers', path: '/publishers', entries:
    end

    def publisher_issues name, page:
      issues = all_issues.select { it.publisher.to_s == name }

      acquisition_feed title: name.empty? ? '(no publisher)' : name, path: "/publishers/#{escape name}", issues:, page:
    end

    def series
      entries = catalog.series.map do |series|
        query = URI.encode_www_form(publisher: series.publisher.to_s, series: series.name.to_s, volume: series.volume.to_s)
        navigation_link "#{series_title series} (#{series.issue_count})", "/series/issues?#{query}", kind: :acquisition
      end

      navigation_feed title: 'Series', path: '/series', entries:
    end

    def series_issues publisher:, series:, volume:, page:
      issues = all_issues.select { [it.publisher.to_s, it.series.to_s, it.volume.to_s] == [publisher, series, volume] }
      query  = URI.encode_www_form(publisher:, series:, volume:)

      acquisition_feed title: series, path: "/series/issues?#{query}", issues:, page:
    end

    def lists
      entries = ReadingLists.new(library:).all.map do |list|
        navigation_link "#{list.name} (#{list.items.size})", "/lists/#{escape list.slug}", kind: :acquisition
      end

      navigation_feed title: 'Lists', path: '/lists', entries:
    end

    # nil for a List that isn't there
    def list_issues slug, page:
      list = ReadingLists.new(library:).find slug
      return nil if list.nil?

      resolver = Resolver.new(library.index, library:)
      issues   = list.items.filter_map { resolver.issue it }

      acquisition_feed title: list.name, path: "/lists/#{escape list.slug}", issues:, page:
    end

    def recent page:
      issues = library.index.issues.sort_by { [-it.added.to_f, it.path] }

      acquisition_feed title: 'Recently Added', path: '/recent', issues:, page:
    end

    def search query, page:
      issues = Search.new(library:).issues query.to_s

      acquisition_feed title: "Search: #{query}", path: "/search?#{URI.encode_www_form q: query.to_s}", issues:, page:
    end

    def open_search_description
      url = OPDS::OpenSearchURL.new template: "#{ATOM_PREFIX}/search?q={searchTerms}", type: OPDS::MediaType::ACQUISITION_FEED

      OPDS::OpenSearchDescription.new short_name: library.name, description: "Search #{library.name}", urls: [url]
    end

    private

    attr_reader :library, :feed_format, :read

    def all_issues
      @all_issues ||= Search.new(library:).issues ''
    end

    def catalog = Catalog.new(all_issues)

    def escape(text) = ERB::Util.url_encode(text)

    def series_title series
      [series.name || '(no series)', series.volume && format('v%02d', series.volume), series.year && "(#{series.year})"]
        .compact.join(' ')
    end

    def feed_type kind
      return OPDS::MediaType::OPDS_JSON if feed_format == :json

      kind == :navigation ? OPDS::MediaType::NAVIGATION_FEED : OPDS::MediaType::ACQUISITION_FEED
    end

    def navigation_link title, path, kind:
      OPDS::Link.new href: "#{prefix}#{path}", title:, type: feed_type(kind), rels: ['subsection']
    end

    def search_link
      if feed_format == :json
        OPDS::Link.new href: "#{prefix}/search{?query}", rels: ['search'], templated: true, type: OPDS::MediaType::OPDS_JSON
      else
        OPDS::Link.new href: "#{prefix}/opensearch.xml", rels: ['search'], type: OPDS::MediaType::OPEN_SEARCH_DESCRIPTION
      end
    end

    def common_links path, kind:
      [
        OPDS::Link.new(href: "#{prefix}#{path}", rels: ['self'], type: feed_type(kind)),
        OPDS::Link.new(href: prefix, rels: ['start'], type: feed_type(:navigation)),
        search_link
      ]
    end

    def navigation_feed title:, path:, entries:, links: []
      all_links = (common_links(path, kind: :navigation) + links).uniq(&:href)

      OPDS::Feed.new title:, identifier: "urn:longbox:#{library.id}:#{path}", links: all_links, navigation: entries
    end

    def acquisition_feed title:, path:, issues:, page:
      issues    = read_filtered issues
      page      = [page.to_i, 1].max
      last_page = [(issues.size + PAGE_SIZE - 1) / PAGE_SIZE, 1].max
      on_page   = issues.slice((page - 1) * PAGE_SIZE, PAGE_SIZE) || []
      links     = common_links(path_with(path, read:, page:), kind: :acquisition) + paging_links(path, page:, last_page:)

      OPDS::Feed.new title:,
                     identifier:      "urn:longbox:#{library.id}:#{path}",
                     links:,
                     facet_groups:    [read_facets(path)],
                     publications:    on_page.map { OPDSPublication.new(library:, issue: it, progress:).to_publication },
                     number_of_items: issues.size,
                     items_per_page:  PAGE_SIZE,
                     current_page:    feed_format == :json ? page : nil,
                     start_index:     feed_format == :json ? nil : ((page - 1) * PAGE_SIZE) + 1
    end

    def read_filtered issues
      return issues if read.nil?

      resolver = Resolver.new(library.index, library:)
      read_ids = progress.read_references.filter_map { resolver.issue(it)&.id }

      issues.select { read_ids.include?(it.id) == (read == 'yes') }
    end

    def read_facets path
      links = READ_FACETS.map do |title, value|
        OPDS::Link.new href:         "#{prefix}#{path_with path, read: value, page: 1}",
                       title:,
                       type:         feed_type(:acquisition),
                       active_facet: value == read
      end

      OPDS::FacetGroup.new title: 'Read', links:
    end

    def paging_links path, page:, last_page:
      links = [
        page_link(path, 'first', 1),
        page_link(path, 'last', last_page)
      ]
      links << page_link(path, 'previous', page - 1) if page > 1
      links << page_link(path, 'next', page + 1) if page < last_page

      links
    end

    def page_link path, rel, number
      OPDS::Link.new href: "#{prefix}#{path_with path, read:, page: number}", rels: [rel], type: feed_type(:acquisition)
    end

    # The path with the read facet and page number, leaving out the defaults
    def path_with path, read:, page:
      parameters = []
      parameters << "read=#{read}" if read
      parameters << "page=#{page}" if page > 1
      return path if parameters.empty?

      separator = path.include?('?') ? '&' : '?'
      "#{path}#{separator}#{parameters.join '&'}"
    end

    def progress
      @progress ||= Progress.new(library:)
    end
  end
end
