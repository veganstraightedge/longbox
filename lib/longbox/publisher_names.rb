module Longbox
  # A library's publisher names: the known publishers, and other names for them (aliases).
  class PublisherNames
    def initialize publishers:, aliases:
      @publishers = publishers.compact
      @aliases    = aliases.to_h
    end

    # The canonical name for a publisher: an alias's canonical name or a known publisher as it's
    # listed, ignoring case, or else the name as it is.
    def canonical name
      return nil if name.nil?

      canonical_name, = aliases.find { |_canonical, other_names| Array(other_names).any? { it.to_s.casecmp? name } }
      return canonical_name if canonical_name

      publishers.find { it.casecmp? name } || name
    end

    private

    attr_reader :publishers, :aliases
  end
end
