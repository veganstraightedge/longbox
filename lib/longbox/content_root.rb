require 'fileutils'
require 'yaml'

module Longbox
  # A folder holding a library's comic files: Inbox/, Publishers/ and anything else.
  class ContentRoot
    BACKUP_FOLDER = '_longbox-backup'.freeze
    MARKER        = '_longbox-content.yml'.freeze

    attr_reader :id, :path

    def initialize id:, path:
      @id   = id
      @path = File.expand_path path
    end

    def reachable? = File.directory? path

    def marker_path = File.join(path, MARKER)
    def backup_path = File.join(path, BACKUP_FOLDER)

    # Writes the marker naming this root's library, unless it has one.
    def mark library_id:
      return if File.exist? marker_path

      marker = { 'library_id' => library_id, 'root_id' => id, 'created' => Time.now.utc.iso8601 }
      File.write marker_path, YAML.dump(marker)
    end

    # Replaces the backup with copies of these files and folders.
    def back_up sources
      FileUtils.rm_rf backup_path
      FileUtils.mkdir_p backup_path

      sources.select { File.exist? it }.each { FileUtils.cp_r it, backup_path }
    end

    # The absolute path of a path relative to this root.
    def absolute relative_path
      File.join path, relative_path
    end

    # The path relative to this root, `/`-separated, of an absolute path inside it.
    def relative absolute_path
      expanded = File.expand_path absolute_path

      expanded.delete_prefix("#{path}/")
    end

    def include? absolute_path
      File.expand_path(absolute_path).start_with? "#{path}/"
    end
  end
end
