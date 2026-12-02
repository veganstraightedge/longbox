require 'comicinfo'

module Longbox
  # The series, volume, number, year and publisher a comic's file name gives, read by comicinfo's
  # FilenameCleaner with the library's rules: the name is cleaned first, then parsed.
  class FilenameDetails
    def initialize filename, cleaner:
      @name    = File.basename filename, '.*'
      @cleaner = cleaner
    end

    def to_h
      {
        number:    text(issue.number),
        publisher: text(issue.publisher),
        series:    text(issue.series),
        volume:    integer(issue.volume),
        year:      integer(issue.year)
      }
    end

    private

    attr_reader :name, :cleaner

    def issue
      @issue ||= cleaner.parse cleaner.clean(name)
    end

    def text value
      stripped = value.to_s.strip

      stripped.empty? ? nil : stripped
    end

    def integer value
      value == ComicInfo::Enums::DEFAULT_INTEGER ? nil : value
    end
  end
end
