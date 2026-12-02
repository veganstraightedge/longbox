module Longbox
  # An edit or move queued while a content root is unreachable, in _longbox/pending/<uuid>.yml.
  class PendingEntry
    EDIT = 'edit'.freeze
    MOVE = 'move'.freeze

    attr_reader :path

    def initialize path:
      @file = YamlFile.new path
      @path = path
      @data = file.read
    end

    def id = File.basename(path, '.yml')

    def created   = Timestamp.new(data['created']).to_s
    def kind      = data['kind']
    def reference = Reference.from_yaml(data['ref'] || {})
    def changes   = data['changes'] || {}

    def destination
      mapping = data['destination']

      mapping && Reference.from_yaml(mapping)
    end

    def edit? = kind == EDIT
    def move? = kind == MOVE

    def created= time
      data['created'] = time
    end

    def kind= kind
      data['kind'] = kind
    end

    def reference= reference
      data['ref'] = reference.to_yaml
    end

    def changes= changes
      data['changes'] = changes
    end

    def destination= destination
      data['destination'] = destination.to_yaml
    end

    def save = file.write(data)
    def delete = file.delete

    private

    attr_reader :file, :data
  end
end
