module Longbox
  # A time as the library files keep it: an ISO 8601 UTC string, such as '2026-12-02T01:00:35Z'.
  class Timestamp
    def self.now = new(Time.now).to_s

    def initialize value
      @value = value
    end

    # The string, from a Time (as YAML reads an unquoted time) or a string as it is.
    def to_s
      return value.utc.iso8601 if value.is_a? Time

      value&.to_s
    end

    private

    attr_reader :value
  end
end
