require 'opds/feed'
require 'rack'

module Longbox
  # Serves a library as an OPDS catalog: a plain Rack app.
  #
  #   /opds                      OPDS 1.2 (Atom)        /opds/v2 ...  the same in OPDS 2.0 (JSON)
  #   /opds/publishers           /opds/publishers/<name>
  #   /opds/series               /opds/series/issues?publisher=&series=&volume=
  #   /opds/lists                /opds/lists/<slug>
  #   /opds/recent               /opds/search?q=QUERY (/opds/v2/search?query=QUERY)
  #   /opds/opensearch.xml
  #   /opds/issues/<fingerprint>/file/<file name>   /cover   /pages/<n>?width=<max width>
  #
  # Acquisition feeds take ?page=N. With a user and password, every request needs HTTP Basic auth.
  class OPDSServer
    ATOM_CONTENT_TYPES = {
      acquisition: OPDS::MediaType::ACQUISITION_FEED,
      navigation:  OPDS::MediaType::NAVIGATION_FEED
    }.freeze

    def initialize library:
      @library = library
    end

    # The Rack app, behind HTTP Basic auth when there's a user and password
    def to_app user: nil, password: nil
      server = self
      return server if user.to_s.empty? || password.to_s.empty?

      Rack::Auth::Basic.new(server, 'Longbox') do |given_user, given_password|
        Rack::Utils.secure_compare(given_user, user) & Rack::Utils.secure_compare(given_password, password)
      end
    end

    def call environment
      request = Rack::Request.new environment
      return not_found unless request.get? || request.head?

      route request
    rescue Error => e
      [404, { 'content-type' => 'text/plain' }, [e.message]]
    end

    private

    attr_reader :library

    def route request
      path = request.path_info.chomp('/')

      case path
      when '', '/'                             then redirect OPDSCatalog::ATOM_PREFIX
      when '/opds/opensearch.xml'              then open_search
      when %r{\A/opds/issues/(\h{64})/file(/[^/]+)?\z} then file Regexp.last_match(1)
      when %r{\A/opds/issues/(\h{64})/cover\z} then cover Regexp.last_match(1)
      when %r{\A/opds/issues/(\h{64})/pages/(\d+)\z}
        page Regexp.last_match(1), Regexp.last_match(2), width: request.params['width'], record: request.get?
      when %r{\A/opds/v2(/.*)?\z}              then feed request, :json, Regexp.last_match(1).to_s
      when %r{\A/opds(/.*)?\z}                 then feed request, :atom, Regexp.last_match(1).to_s
      else
        not_found
      end
    end

    def feed request, feed_format, path
      catalog = OPDSCatalog.new(library:, feed_format:, read: request.params['read'])
      page    = request.params['page'].to_i
      found   = catalog_feed catalog, request, path, page
      return not_found if found.nil?

      respond_with_feed found.first, kind: found.last, feed_format:
    end

    # [feed, kind] or nil
    def catalog_feed catalog, request, path, page
      params = request.params

      case path
      when ''              then [catalog.root, :navigation]
      when '/publishers'   then [catalog.publishers, :navigation]
      when '/series'       then [catalog.series, :navigation]
      when '/lists'        then [catalog.lists, :navigation]
      when '/recent'       then [catalog.recent(page:), :acquisition]
      when '/search'       then [catalog.search(params['q'] || params['query'], page:), :acquisition]
      when '/series/issues'
        [catalog.series_issues(publisher: params['publisher'].to_s, series: params['series'].to_s,
                               volume: params['volume'].to_s, page:), :acquisition]
      when %r{\A/publishers/(.+)\z}
        [catalog.publisher_issues(Rack::Utils.unescape_path(Regexp.last_match(1)), page:), :acquisition]
      when %r{\A/lists/(.+)\z}
        list = catalog.list_issues Rack::Utils.unescape_path(Regexp.last_match(1)), page: page
        list && [list, :acquisition]
      end
    end

    def respond_with_feed found, kind:, feed_format:
      if feed_format == :json
        [200, { 'content-type' => OPDS::MediaType::OPDS_JSON }, [found.to_json]]
      else
        [200, { 'content-type' => ATOM_CONTENT_TYPES.fetch(kind) }, [found.to_atom]]
      end
    end

    def open_search
      description = OPDSCatalog.new(library:, feed_format: :atom).open_search_description

      [200, { 'content-type' => OPDS::MediaType::OPEN_SEARCH_DESCRIPTION }, [description.to_xml]]
    end

    # The issue with this fingerprint. Files with the same fingerprint are the same comic, so the
    # first reachable copy by root and path (else the first) stands for them all.
    def issue fingerprint
      # A request path is binary, and SQLite binds a binary string as a BLOB, which no TEXT equals
      text   = fingerprint.downcase.encode Encoding::UTF_8
      copies = library.index.select 'SELECT * FROM issues WHERE fingerprint = ?', [text]
      found  = Resolver.new(library.index, library:).first_reachable copies
      raise Error, "No issue #{fingerprint}" if found.nil?

      found
    end

    def file id
      found = issue id
      root  = library.content_root found.root
      path  = root.absolute found.path
      return unavailable(found) unless root.reachable? && File.exist?(path)

      type    = OPDSCatalog::MEDIA_TYPES.fetch(File.extname(path).downcase, 'application/octet-stream')
      headers = {
        'content-type'        => type,
        'content-length'      => File.size(path).to_s,
        'content-disposition' => "attachment; filename=\"#{found.file_name.tr('"', "'")}\""
      }

      [200, headers, FileBody.new(path)]
    end

    # A file's bytes, a chunk at a time, so a big comic isn't read into memory
    class FileBody
      CHUNK_SIZE = 1_048_576

      def initialize path
        @path = path
      end

      def each
        File.open @path, 'rb' do |file|
          while (chunk = file.read CHUNK_SIZE)
            yield chunk
          end
        end
      end
    end

    def cover id
      image = IssueImages.new(library:, issue: issue(id)).cover
      return not_found if image.nil?

      [200, { 'content-type' => image.content_type }, [image.data]]
    end

    # A streamed page, which also records it as the issue's progress (read on its last page)
    def page id, number, width:, record:
      found     = issue id
      max_width = width.to_s.empty? ? nil : width.to_i
      images    = IssueImages.new(library:, issue: found)
      image     = images.page number.to_i, max_width: max_width

      Progress.new(library:).record found, page: number.to_i + 1, pages: images.page_count if record

      [200, { 'content-type' => image.content_type }, [image.data]]
    end

    def unavailable found
      [404, { 'content-type' => 'text/plain' }, ["#{found.path} is on #{found.root}, which isn't reachable"]]
    end

    def redirect location
      [302, { 'location' => location }, []]
    end

    def not_found
      [404, { 'content-type' => 'text/plain' }, ['Not found']]
    end
  end
end
