module Longbox
  # A library's favorite issues, in _longbox/favorites.yml. Keys it doesn't know are kept.
  class Favorites
    FILENAME = 'favorites.yml'.freeze

    attr_reader :items

    def initialize library:
      @file  = YamlFile.new library.state_path(FILENAME)
      @data  = file.read
      @items = (data['items'] || []).map { Reference.from_yaml it }
    end

    def include?(reference) = items.include?(reference)

    def add reference
      items << reference unless include? reference
    end

    def remove reference
      items.delete reference
    end

    def save
      data['items'] = items.map(&:to_yaml)

      file.write data
    end

    private

    attr_reader :file, :data
  end
end
