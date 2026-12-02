module Longbox
  # Points Lists, favorites and reading progress at an issue's new place after it moves, so
  # their stored paths stay current (they'd still resolve by fingerprint or id, but paths are
  # what a person reads).
  class ReferenceUpdater
    def initialize library:
      @library = library
    end

    def moved from:, to:
      update_lists from, to
      update_favorites from, to
      update_progress from, to
    end

    private

    attr_reader :library

    def update_lists from, to
      ReadingLists.new(library:).all.each do |list|
        changed = false

        list.items.each_with_index do |item, index|
          next unless item.points_at? from

          list.items[index] = to
          changed = true
        end

        list.save if changed
      end
    end

    def update_favorites from, to
      favorites = Favorites.new(library:)
      index     = favorites.items.index { it.points_at? from }
      return if index.nil?

      favorites.items[index] = to
      favorites.save
    end

    def update_progress from, to
      Dir.glob(library.state_path(Progress::FOLDER, '*.yml')).each do |path|
        file    = YamlFile.new path
        data    = file.read
        entries = data['issues'] || []
        moved   = entries.select { Reference.from_yaml(it['ref'] || {}).points_at? from }
        next if moved.empty?

        moved.each { it['ref'] = to.to_yaml }
        file.write data
      end
    end
  end
end
