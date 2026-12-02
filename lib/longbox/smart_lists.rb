module Longbox
  # A library's smart lists (saved searches), in _longbox/smart-lists/.
  class SmartLists
    FOLDER = 'smart-lists'.freeze

    def initialize library:
      @library = library
    end

    def all
      paths = Dir.glob File.join(folder, '*.yml')

      paths.map { SmartList.new path: it, library: }.sort_by { it.name.downcase }
    end

    # The smart list with this name, ignoring case, or this slug.
    def find name
      all.find { it.name.casecmp?(name) } || all.find { it.slug == name }
    end

    def create name, query:
      existing = all.find { it.name.casecmp? name }
      raise Error, "There's already a smart list named #{existing.name}" if existing

      slug       = Slug.new(name, taken: all.map(&:slug)).to_s
      smart_list = SmartList.new path: File.join(folder, "#{slug}.yml"), library: library
      smart_list.name  = name
      smart_list.query = query
      smart_list.save

      smart_list
    end

    private

    attr_reader :library

    def folder = library.state_path(FOLDER)
  end
end
