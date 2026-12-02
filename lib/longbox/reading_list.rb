module Longbox
  # A List: a named, ordered list of issue references, in _longbox/lists/<slug>.yml.
  # The same issue may be in it more than once. Keys it doesn't know are kept.
  class ReadingList
    attr_reader :items

    def initialize path:
      @file  = YamlFile.new path
      @data  = file.read
      @items = (data['items'] || []).map { Reference.from_yaml it }
    end

    def path = file.path
    def slug = File.basename(path, '.yml')

    def name    = data['name'] || slug
    def created = Timestamp.new(data['created']).to_s
    def updated = Timestamp.new(data['updated']).to_s

    def name= name
      data['name'] = name
    end

    def add reference
      items << reference
    end

    def remove index
      check index

      items.delete_at index
    end

    def move from, to
      check from
      check to

      items.insert to, items.delete_at(from)
    end

    def save
      now = Timestamp.now

      data['name']    = name
      data['created'] = created || now
      data['updated'] = now
      data['items']   = items.map(&:to_yaml)

      file.write data
    end

    def delete = file.delete

    private

    attr_reader :file, :data

    def check index
      return if index.is_a?(Integer) && index >= 0 && index < items.size

      raise Error, "No item #{index} in the List #{name}"
    end
  end
end
