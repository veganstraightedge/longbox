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

    def read_references
      Dir.glob(File.join(folder, '*.yml')).flat_map do |path|
        raw_entries = YamlFile.new(path).read['issues'] || []

        raw_entries.select { it['read'] == true }.map { Reference.from_yaml it['ref'] || {} }
      end
    end

    private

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
