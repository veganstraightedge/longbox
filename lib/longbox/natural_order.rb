module Longbox
  # Sorts text with the numbers in it by their value: 2 before 10, 1 before 1.5 before 1A.
  class NaturalOrder
    def initialize text
      @text = text.to_s
    end

    def key
      text.downcase.scan(/\d+|\D+/).map do |chunk|
        chunk.match?(/\A\d/) ? [0, chunk.to_i, ''] : [1, 0, chunk]
      end
    end

    private

    attr_reader :text
  end
end
