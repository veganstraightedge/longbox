module Longbox
  # A library's Lists, in _longbox/lists/.
  class ReadingLists
    FOLDER = 'lists'.freeze

    def initialize library:
      @library = library
    end

    def all
      paths = Dir.glob File.join(folder, '*.yml')

      paths.map { ReadingList.new path: it }.sort_by { it.name.downcase }
    end

    # The List with this name, ignoring case, or this slug.
    def find name
      all.find { it.name.casecmp?(name) } || all.find { it.slug == name }
    end

    def create name
      existing = all.find { it.name.casecmp? name }
      raise Error, "There's already a List named #{existing.name}" if existing

      slug = Slug.new(name, taken: all.map(&:slug)).to_s
      list = ReadingList.new path: File.join(folder, "#{slug}.yml")
      list.name = name
      list.save

      list
    end

    private

    attr_reader :library

    def folder = library.state_path(FOLDER)
  end
end
