require 'date'
require 'fileutils'
require 'digest'
require 'yaml'

module Longbox
  # A library's settings, read from its _longbox.yml.
  #
  # Keys this class doesn't know are kept and written back unchanged. Reading never writes:
  # only #save does, for an explicit change to the library's settings.
  class Config
    FILENAME = '_longbox.yml'.freeze

    ARCHIVE_ROOT_ID           = 'archive'.freeze
    DEFAULT_FILENAME_TEMPLATE = '{series:sort} v{volume:2} {number:3} ({year})'.freeze
    DEFAULT_ROOT_ID           = 'main'.freeze
    VERSION                   = 1

    attr_reader :path

    def initialize path:
      @path = File.expand_path path
      @data = File.exist?(@path) ? read : {}

      migrate_sync_destination
    end

    def version = data.fetch :version, VERSION

    def created     = time data[:created]
    def updated     = time data[:updated]
    def last_synced = time data[:last_synced]

    # The id written in _longbox.yml, or else the one derived from the metadata root's path
    def id   = data[:id] || derived_id
    def name = data[:name] || File.basename(File.dirname(path))

    def organize? = data.fetch :organize, true

    def filename_template = data[:filename_template] || DEFAULT_FILENAME_TEMPLATE

    def content_roots
      roots = data[:content_roots] || [{ 'id' => DEFAULT_ROOT_ID, 'path' => '.' }]

      roots.map { { id: it['id'].to_s, path: it['path'].to_s } }
    end

    def inbox_root      = data[:inbox_root] || content_roots.first[:id]
    def publishers_root = data[:publishers_root] || inbox_root

    def publishers        = data[:publishers] || []
    def publisher_aliases = data[:publisher_aliases] || {}
    def tags              = data[:tags] || []
    def exceptions        = data[:exceptions] || []

    def sync_destination = data[:sync_destination]

    def content_roots= roots
      data[:content_roots] = roots.map { { 'id' => it[:id], 'path' => it[:path] } }
    end

    def exceptions= exceptions
      data[:exceptions] = exceptions
    end

    def filename_template= template
      data[:filename_template] = template
    end

    def inbox_root= root_id
      data[:inbox_root] = root_id
    end

    def last_synced= time
      data[:last_synced] = time
    end

    def name= name
      data[:name] = name
    end

    def organize= organize
      data[:organize] = organize
    end

    def publisher_aliases= aliases
      data[:publisher_aliases] = aliases
    end

    def publishers= publishers
      data[:publishers] = publishers
    end

    def publishers_root= root_id
      data[:publishers_root] = root_id
    end

    def tags= tags
      data[:tags] = tags
    end

    # Writes _longbox.yml: stamps `updated` (and `created`, `version` and `id` when missing).
    def save
      now = Time.now.utc.iso8601

      data[:version] ||= VERSION
      data[:created] ||= now
      data[:updated]   = now
      data[:id]      ||= derived_id

      FileUtils.mkdir_p File.dirname(path)
      File.write path, YAML.dump(data.transform_keys(&:to_s))
    end

    private

    attr_reader :data

    def read
      loaded = YAML.safe_load_file(path, permitted_classes: [Date, Time]) || {}

      loaded.to_h { |key, value| [key.to_sym, value] }
    end

    # Libraries from Longbox's scripts copied themselves to a drive at sync_destination.
    # That drive is now the archive content root, where Publishers/ lives. In memory only:
    # sync_destination stays (sync.rb still reads it), and nothing is written until a save.
    def migrate_sync_destination
      return if data.key? :content_roots
      return if sync_destination.nil?

      self.content_roots   = [{ id: DEFAULT_ROOT_ID, path: '.' }, { id: ARCHIVE_ROOT_ID, path: sync_destination }]
      self.inbox_root      = DEFAULT_ROOT_ID
      self.publishers_root = ARCHIVE_ROOT_ID
    end

    # The first 32 hex characters of the SHA-256 of the metadata root's absolute path, as a
    # lowercase UUID, so a library without an id has the same one every time it's opened
    def derived_id
      hex = Digest::SHA256.hexdigest(File.dirname(path))[0, 32]

      [hex[0, 8], hex[8, 4], hex[12, 4], hex[16, 4], hex[20, 12]].join '-'
    end

    def time value
      value.is_a?(Time) ? value.utc.iso8601 : value
    end
  end
end
