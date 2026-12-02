require 'strscan'

module Longbox
  # A search query: space-separated terms that must all match.
  #
  # A term is `field:value`, `field:"quoted value"`, or a bare word or "quoted words" searched
  # for in every full-text column.
  class Query
    # exact: field:=value, matching the whole value
    Term = Data.define :exact, :field, :value do
      def initialize field:, value:, exact: false
        super
      end
    end

    FIELDS = %w[
      arc artist character format genre imprint missing number path publisher read series tag team title volume
      writer year
    ].freeze

    def initialize text
      @text = Array(text).join ' '
    end

    def terms
      @terms ||= tokens.map { validated it }
    end

    def empty? = terms.empty?

    private

    attr_reader :text

    def tokens
      scanner = StringScanner.new text.strip
      found   = []

      until scanner.eos?
        scanner.skip(/\s+/)

        # A field term only when the text before the first colon is ASCII letters, so 12:30 is text
        if scanner.scan(/([A-Za-z]+):="([^"]*)"?/) || scanner.scan(/([A-Za-z]+):=(\S*)/)
          found << Term.new(exact: true, field: scanner[1].downcase, value: scanner[2])
        elsif scanner.scan(/([A-Za-z]+):"([^"]*)"?/) || scanner.scan(/([A-Za-z]+):(\S+)/)
          found << Term.new(field: scanner[1].downcase, value: scanner[2])
        elsif scanner.scan(/"([^"]*)"?/) || scanner.scan(/(\S+)/)
          found << Term.new(field: nil, value: scanner[1])
        end
      end

      # An exact term's empty value means no value; any other empty term is nothing
      found.reject { !it.exact && it.value.strip.empty? }
    end

    def validated term
      return term if term.field.nil?

      raise Error, "Unknown search field: #{term.field}" unless FIELDS.include? term.field
      raise Error, 'read: is yes or no' if term.field == 'read' && !%w[yes no].include?(term.value.downcase)
      raise Error, 'missing: is metadata' if term.field == 'missing' && term.value.downcase != 'metadata'
      return term.with(exact: false) if %w[missing read].include? term.field

      term
    end
  end
end
