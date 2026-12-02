module Longbox
  # Finds a library's issues in its index with a Query.
  #
  # Text fields match case-insensitively as substrings, or with field:=value the whole value
  # (field:="" for none); year, number and volume match exactly.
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
      when nil       then full_text value
      when 'missing' then ['metadata_source = ?', [IssueFile::FILENAME]]
      when 'number'  then equals 'number', value
      when 'read'    then read value
      when 'volume'  then equals 'volume', value.empty? ? nil : value.to_i
      when 'year'    then equals 'year', value.empty? ? nil : value.to_i
      else
        columns = text_columns term.field
        term.exact ? matches_any(columns, value) : contains_any(columns, value)
      end
    end

    def text_columns field
      case field
      when 'arc'       then ['story_arc']
      when 'artist'    then ARTIST_COLUMNS
      when 'character' then ['characters']
      when 'format'    then ['format']
      when 'genre'     then ['genre']
      when 'imprint'   then ['imprint']
      when 'path'      then ['path']
      when 'publisher' then ['publisher']
      when 'series'    then ['series']
      when 'tag'       then ['tags']
      when 'team'      then ['teams']
      when 'title'     then ['title']
      when 'writer'    then ['writer']
      end
    end

    # Equal, or with no value for nil
    def equals column, value
      return ["(#{column} IS NULL OR #{column} = '')", []] if value.nil? || value == ''

      ["#{column} = ?", [value]]
    end

    def contains_any columns, value
      conditions = columns.map { "#{it} LIKE ? ESCAPE '\\'" }

      ["(#{conditions.join ' OR '})", columns.map { like_pattern value }]
    end

    # The whole value, ignoring ASCII case, in any of the columns; no value in all of them for ""
    def matches_any columns, value
      if value.empty?
        conditions = columns.map { "(#{it} IS NULL OR #{it} = '')" }
        return ["(#{conditions.join ' AND '})", []]
      end

      conditions = columns.map { "lower(#{it}) = lower(?)" }
      ["(#{conditions.join ' OR '})", columns.map { value }]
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
