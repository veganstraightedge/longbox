module Longbox
  # A saved search, in _longbox/smart-lists/<slug>.yml. Keys it doesn't know are kept.
  class SmartList
    def initialize path:, library:
      @file    = YamlFile.new path
      @data    = file.read
      @library = library
    end

    def path = file.path
    def slug = File.basename(path, '.yml')

    def name    = data['name'] || slug
    def query   = data['query'].to_s
    def created = Timestamp.new(data['created']).to_s
    def updated = Timestamp.new(data['updated']).to_s

    def name= name
      data['name'] = name
    end

    def query= query
      Query.new(query).terms

      data['query'] = query
    end

    def issues = Search.new(library:).issues(query)

    def save
      now = Timestamp.now

      data['name']    = name
      data['query']   = query
      data['created'] = created || now
      data['updated'] = now

      file.write data
    end

    def delete = file.delete

    private

    attr_reader :file, :data, :library
  end
end
