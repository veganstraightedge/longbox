require 'date'
require 'yaml'

module Longbox
  # A library's settings, read from its _longbox.yml.
  #
  # Keys this class doesn't know are kept and written back unchanged.
  class Config
    FILENAME = '_longbox.yml'.freeze

    DEFAULT_FILENAME_TEMPLATE = '{series:sort} v{volume:2} {number:3} ({year})'.freeze
    DEFAULT_ROOT_ID           = 'main'.freeze
    VERSION                   = 1

    attr_reader :path

    def initialize path:
      @path = File.expand_path path
      @data = File.exist?(@path) ? read : {}
    end

    def version = data.fetch :version, VERSION

    def created     = time data[:created]
    def updated     = time data[:updated]
    def last_synced = time data[:last_synced]

    def id   = data[:id]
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

    private

    attr_reader :data

    def read
      loaded = YAML.safe_load_file(path, permitted_classes: [Date, Time]) || {}

      loaded.to_h { |key, value| [key.to_sym, value] }
    end

    def time value
      value.is_a?(Time) ? value.utc.iso8601 : value
    end
  end
end
