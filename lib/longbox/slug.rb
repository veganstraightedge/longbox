module Longbox
  # A name made safe for a file name: "Summer Reading" becomes summer-reading.
  #
  # Unicode NFKD, combining marks dropped, lowercased, each run of characters outside a-z0-9
  # becomes "-", and "-" trimmed. Empty is "untitled". A slug already taken gets -2, -3, ...
  class Slug
    UNTITLED = 'untitled'.freeze

    def initialize name, taken: []
      @name  = name.to_s
      @taken = taken
    end

    def to_s
      return base unless taken.include? base

      number = 2
      number += 1 while taken.include? "#{base}-#{number}"

      "#{base}-#{number}"
    end

    private

    attr_reader :name, :taken

    def base
      @base ||= begin
        plain = name.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase
        slug  = plain.gsub(/[^a-z0-9]+/, '-').delete_prefix('-').delete_suffix('-')

        slug.empty? ? UNTITLED : slug
      end
    end
  end
end
