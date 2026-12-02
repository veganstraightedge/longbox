require 'date'
require 'fileutils'
require 'yaml'

module Longbox
  # A YAML mapping in a file, read as a Hash with string keys.
  class YamlFile
    attr_reader :path

    def initialize path
      @path = path
    end

    def exist? = File.exist? path

    def read
      return {} unless exist?

      loaded = YAML.safe_load_file(path, permitted_classes: [Date, Time]) || {}
      loaded.is_a?(Hash) ? loaded : {}
    end

    def write mapping
      FileUtils.mkdir_p File.dirname(path)
      File.write path, YAML.dump(mapping)
    end

    def delete
      FileUtils.rm_f path
    end
  end
end
