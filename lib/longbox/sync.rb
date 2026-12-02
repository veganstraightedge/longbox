require 'fileutils'
require 'find'

module Longbox
  # Backs a whole library up to another folder (another drive), which is itself a library.
  #
  # The metadata root is copied to the destination, and each other reachable content root to
  # <destination>/<root id>/. One way, adding and updating only, like `rsync -a` without
  # `--delete`: a file is copied when it's missing or its size or modified time differ, and
  # nothing is ever deleted at the destination. The copy's _longbox.yml lists its content roots
  # inside it. Stamps last_synced before copying, so the copy has it too. Modified times are
  # compared to the millisecond, and copied.
  class Sync
    Result = Data.define :copied, :updated, :unreachable

    def initialize library:
      @library = library
    end

    def sync destination
      destination = File.expand_path destination
      counts      = { copied: 0, updated: 0 }
      unreachable = []

      sources = [library.path, *library.content_roots.map(&:path)]
      raise Error, "#{destination} is inside the library" if sources.any? { "#{destination}/".start_with? "#{it}/" }

      library.config.last_synced = Timestamp.now
      library.config.save
      copy_folder library.path, destination, counts

      library.content_roots.each do |root|
        next if root.path == library.path

        if root.reachable?
          copy_folder root.path, File.join(destination, root.id), counts
        else
          unreachable << root.id
        end
      end

      write_copy_config destination

      Result.new(copied: counts[:copied], unreachable:, updated: counts[:updated])
    end

    private

    attr_reader :library

    def copy_folder source, target, counts
      Find.find source do |path|
        next unless File.file? path

        relative = path.delete_prefix "#{source}/"
        copy_file path, File.join(target, relative), counts
      end
    end

    def copy_file source, target, counts
      exists = File.exist? target
      return if exists && File.size(target) == File.size(source) && milliseconds(target) == milliseconds(source)

      FileUtils.mkdir_p File.dirname(target)
      FileUtils.cp source, target, preserve: true
      counts[exists ? :updated : :copied] += 1
    end

    # A file's modified time in whole milliseconds, as precise as every volume keeps it
    def milliseconds(path) = (File.mtime(path).to_r * 1000).floor

    # The copy's _longbox.yml, with its content roots inside it
    def write_copy_config destination
      FileUtils.cp library.config.path, File.join(destination, Config::FILENAME)

      copy = Config.new path: File.join(destination, Config::FILENAME)
      copy.content_roots = library.content_roots.map do |root|
        { id: root.id, path: root.path == library.path ? '.' : root.id }
      end
      copy.save
    end
  end
end
