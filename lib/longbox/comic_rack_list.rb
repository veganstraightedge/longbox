require 'nokogiri'

module Longbox
  # ComicRack reading lists (.cbl), shared widely by the community, to and from Lists.
  #
  #   <ReadingList>
  #     <Name>…</Name>
  #     <Books>
  #       <Book Series="Justice League of America" Number="8" Volume="2006" Year="2007">
  #         <Database Name="cv" Series="18127" Issue="108582" />
  #       </Book>
  #     </Books>
  #   </ReadingList>
  #
  # Volume is the year the series began (as Comic Vine names volumes), Year the issue's cover year.
  class ComicRackList
    # Database names in .cbl files, as reference keys
    DATABASES = { 'cv' => :comic_vine, 'gcd' => :gcd, 'metron' => :metron }.freeze

    # A book of a reading list
    Book = Data.define :series, :number, :volume, :year, :ids do
      def to_s = "#{series} ##{number}#{" (#{year})" if year}"
    end

    # The List made, and the books it couldn't find in the index
    Imported = Data.define :list, :unresolved

    # The books written, and how many of the List's items were left out, being missing
    Exported = Data.define :written, :left_out

    def initialize library:
      @library = library
    end

    # Makes a List from a .cbl file, named as it says unless given a name. Each book is found in
    # the index by a database id, else series and number (preferring the same year or volume
    # year). A book it can't find is kept as a missing reference: its ids, and its series, number
    # and year as its path.
    def import path, name: nil
      document = Nokogiri::XML File.read(path)
      root     = document.root
      raise Error, "#{path} is not a ComicRack reading list" unless root&.name == 'ReadingList'

      books      = root.xpath('Books/Book').map { book_from it }
      list       = ReadingLists.new(library:).create(name || root.at_xpath('Name')&.text.to_s.strip)
      unresolved = []

      books.each do |book|
        issue = find book
        unresolved << book if issue.nil?
        list.add issue ? issue.reference : missing_reference(book)
      end

      list.save
      Imported.new(list:, unresolved:)
    end

    # Writes a List as a .cbl file: each issue it can find, with its series, number, volume year,
    # year and database ids
    def export list, path
      resolver = Resolver.new(library.index, library:)
      issues   = list.items.filter_map { resolver.issue it }

      File.write path, document_for(list.name, issues)
      Exported.new(written: issues.size, left_out: list.items.size - issues.size)
    end

    private

    attr_reader :library

    def book_from element
      ids = element.xpath('Database').each_with_object({}) do |database, found|
        key = DATABASES[database['Name'].to_s.downcase]
        found[key] = database['Issue'].to_s if key && !database['Issue'].to_s.empty?
      end

      Book.new ids:,
               number: element['Number'].to_s,
               series: element['Series'].to_s,
               volume: element['Volume']&.to_i,
               year:   element['Year']&.to_i
    end

    def find book
      by_id = Resolver.new(library.index, library:).issue Reference.new(**book.ids) unless book.ids.empty?
      by_id || by_series_and_number(book)
    end

    def by_series_and_number book
      sql        = 'SELECT * FROM issues WHERE lower(series) = lower(?) ORDER BY root, path'
      candidates = library.index.select(sql, [book.series]).select { same_number? it.number, book.number }

      candidates.find { it.year == book.year } ||
        candidates.find { [it.volume, first_years[[it.series, it.volume]]].include? book.volume } ||
        candidates.first
    end

    def same_number?(one, other) = one.to_s.sub(/\A0+(?=\d)/, '') == other.to_s.sub(/\A0+(?=\d)/, '')

    def first_years
      @first_years ||= library.index.first_years
    end

    def missing_reference book
      Reference.new(path: book.to_s, **book.ids)
    end

    def document_for name, issues
      Nokogiri::XML::Builder.new(encoding: 'utf-8') do |xml|
        xml.ReadingList('xmlns:xsd' => 'http://www.w3.org/2001/XMLSchema',
                        'xmlns:xsi' => 'http://www.w3.org/2001/XMLSchema-instance') do
          xml.Name name
          xml.NumIssues issues.size
          xml.Books do
            issues.each { book_element xml, it }
          end
        end
      end.to_xml
    end

    def book_element xml, issue
      attributes = {
        'Series' => issue.series.to_s,
        'Number' => issue.number.to_s,
        'Volume' => (first_years[[issue.series, issue.volume]] || issue.year).to_s,
        'Year'   => issue.year.to_s
      }.reject { |_name, value| value.empty? }

      xml.Book(attributes) do
        xml.Database('Name' => 'cv', 'Issue' => issue.comic_vine) if issue.comic_vine
        xml.Database('Name' => 'gcd', 'Issue' => issue.gcd) if issue.gcd
        xml.Database('Name' => 'metron', 'Issue' => issue.metron) if issue.metron
      end
    end
  end
end
