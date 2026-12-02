module Longbox
  # How far each issue has been read: one file per series, _longbox/progress/<series-slug>.yml.
  #
  # `page` is 1-based, the last page viewed. An issue becomes read on reaching its last page or
  # when marked, and stays read until marked unread.
  class Progress
    FOLDER = 'progress'.freeze

    Entry = Data.define :page, :pages, :read, :reference, :updated

    def initialize library:
      @library = library
    end

    def entry issue
      raw = entries(issue).find { matches? it, issue }

      raw && entry_from(raw)
    end

    def record issue, page:, pages:
      update issue do |raw|
        raw['page']  = page
        raw['pages'] = pages
        raw['read']  = true if page >= pages
      end
    end

    def mark issue, read:
      update(issue) { it['read'] = read }
    end

    # The indexed issues being read: past page 1 and not read, most recently read first
    def in_progress
      resolver = Resolver.new(library.index, library:)
      reading  = raw_entries.select { it['read'] != true && it['page'].to_i > 1 }
      # ISO 8601 sorts as text; an entry with no time sorts last
      ordered  = reading.sort_by { String(Timestamp.new(it['updated']).to_s) }.reverse

      ordered.filter_map { resolver.issue Reference.from_yaml(it['ref'] || {}) }.uniq
    end

    def read_references
      raw_entries.select { it['read'] == true }.map { Reference.from_yaml it['ref'] || {} }
    end

    private

    # Every entry of every series' progress file
    def raw_entries
      Dir.glob(File.join(folder, '*.yml')).flat_map { YamlFile.new(it).read['issues'] || [] }
    end

    attr_reader :library

    def folder = library.state_path(FOLDER)

    def file issue
      slug = Slug.new(issue.series).to_s

      YamlFile.new File.join(folder, "#{slug}.yml")
    end

    def entries(issue) = file(issue).read['issues'] || []

    def update issue
      progress_file = file issue
      data          = progress_file.read
      data['issues'] ||= []

      raw = data['issues'].find { matches? it, issue }
      if raw.nil?
        raw = { 'ref' => issue.reference.to_yaml, 'page' => 0, 'pages' => issue.page_count || 0, 'read' => false }
        data['issues'] << raw
      end

      yield raw
      raw['updated'] = Timestamp.now

      progress_file.write data
    end

    def matches? raw, issue
      reference = Reference.from_yaml raw['ref'] || {}

      reference.points_at? issue.reference
    end

    def entry_from raw
      Entry.new(
        page:      raw['page'],
        pages:     raw['pages'],
        read:      raw['read'] == true,
        reference: Reference.from_yaml(raw['ref'] || {}),
        updated:   Timestamp.new(raw['updated']).to_s
      )
    end
  end
end
