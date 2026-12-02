module Longbox
  # Finds a library's issues in its index with a Query.
  #
  # Text fields match case-insensitively as substrings; year, number and volume match exactly.
  # A bare term matches the start of a word in any full-text column. Results are sorted by
  # publisher, series, volume, number (in natural order) and path.
  class Search
    ARTIST_COLUMNS = %w[penciller inker colorist cover_artist].freeze

    def initialize library:
      @library = library
    end

    def issues query
      conditions = []
      binds      = []

      Query.new(query).terms.each do |term|
        condition, values = condition_for term
        conditions << condition
        binds.concat values
      end

      where  = conditions.empty? ? '' : "WHERE #{conditions.join ' AND '}"
      issues = library.index.select "SELECT * FROM issues #{where}", binds

      issues.sort_by { sort_key it }
    end

    private

    attr_reader :library

    def condition_for term
      value = term.value

      case term.field
      when nil         then full_text value
      when 'arc'       then contains 'story_arc', value
      when 'artist'    then contains_any ARTIST_COLUMNS, value
      when 'character' then contains 'characters', value
      when 'format'    then contains 'format', value
      when 'genre'     then contains 'genre', value
      when 'imprint'   then contains 'imprint', value
      when 'missing'   then ['metadata_source = ?', [IssueFile::FILENAME]]
      when 'number'    then ['number = ?', [value]]
      when 'path'      then contains 'path', value
      when 'publisher' then contains 'publisher', value
      when 'read'      then read value
      when 'series'    then contains 'series', value
      when 'tag'       then contains 'tags', value
      when 'team'      then contains 'teams', value
      when 'title'     then contains 'title', value
      when 'volume'    then ['volume = ?', [value.to_i]]
      when 'writer'    then contains 'writer', value
      when 'year'      then ['year = ?', [value.to_i]]
      end
    end

    def contains column, value
      ["#{column} LIKE ? ESCAPE '\\'", [like_pattern(value)]]
    end

    def contains_any columns, value
      conditions = columns.map { "#{it} LIKE ? ESCAPE '\\'" }

      ["(#{conditions.join ' OR '})", columns.map { like_pattern value }]
    end

    # A LIKE pattern matching the value anywhere, with its % and _ matched literally
    def like_pattern value
      escaped = value.gsub(/[\\%_]/) { "\\#{it}" }

      "%#{escaped}%"
    end

    # Each word must start a word in some full-text column.
    def full_text value
      words = value.split.map { %("#{it.gsub('"', '""')}"*) }

      ['id IN (SELECT rowid FROM issues_fts WHERE issues_fts MATCH ?)', [words.join(' ')]]
    end

    # Issues whose progress says they're read, or the rest.
    def read value
      resolver = Resolver.new(library.index, library:)
      ids      = Progress.new(library:).read_references.filter_map { resolver.issue(it)&.id }.uniq
      operator = value.casecmp?('yes') ? 'IN' : 'NOT IN'

      ["id #{operator} (#{ids.map { '?' }.join ', '})", ids]
    end

    def sort_key issue
      [
        issue.publisher.to_s.downcase,
        issue.series.to_s.downcase,
        issue.volume || 0,
        NaturalOrder.new(issue.number).key,
        issue.path
      ]
    end
  end
end
