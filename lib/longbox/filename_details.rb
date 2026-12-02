module Longbox
  # The series, volume, number, year and publisher a comic's file name gives, as Longbox's
  # scripts named files: "Saga v01 001 (2012) [Image].cbz".
  #
  # Stands in until comicinfo's FilenameCleaner, which will parse names the same way, is released.
  class FilenameDetails
    BRACKETED = /\[([^\]]+)\]/
    GROUPED   = /\([^)]*\)|\[[^\]]*\]|\{[^}]*\}/
    NUMBER    = /(?:\A|\s)(\d{3})(?=\s|\z)|#(\d+)\b/
    VOLUME    = /\bv(\d+)\b/i
    YEAR      = /\((\d{4})\)/

    def initialize filename
      @name = File.basename(filename, '.*').tr('_', ' ').gsub(/[[:space:]]+/, ' ').strip
    end

    def to_h
      {
        number:    number,
        publisher: publisher,
        series:    series,
        volume:    volume,
        year:      year
      }
    end

    private

    attr_reader :name

    def number
      match = name.match NUMBER
      return nil if match.nil?

      digits = match[1] || match[2]
      digits.to_i.to_s
    end

    def publisher = name[BRACKETED, 1]

    def volume
      match = name.match VOLUME

      match && match[1].to_i
    end

    def year
      match = name.match YEAR

      match && match[1].to_i
    end

    def series
      without_details = name.gsub(GROUPED, ' ').gsub(NUMBER, ' ').gsub(VOLUME, ' ').gsub(/@\S+/, ' ')
      squeezed        = without_details.gsub(/[[:space:]]+/, ' ').strip
      unsorted        = squeezed.sub(/\A(.+), The\z/i) { "The #{Regexp.last_match(1)}" }

      unsorted.empty? ? nil : unsorted
    end
  end
end
