require 'find'

module Longbox
  # Brings a library's index up to date with the comic files in its reachable content roots.
  #
  # Only files whose size or modified time changed are read again. Issues of unreachable roots
  # are left as they are, so they can still be browsed and searched.
  class Scanner
    SCRIPTS_FOLDER = 'Scripts'.freeze

    Result = Data.define :added, :updated, :removed, :unreachable

    def initialize library:
      @library = library
    end

    def scan
      counts      = { added: 0, removed: 0, updated: 0 }
      unreachable = []

      library.refresh_content_roots

      library.content_roots.each do |root|
        if root.reachable?
          scan_root root, counts
        else
          unreachable << root.id
        end
      end

      Result.new(added: counts[:added], removed: counts[:removed], unreachable:, updated: counts[:updated])
    end

    # The paths, relative to the root, of the comic files in it.
    def comic_paths root
      paths = []

      Find.find root.path do |absolute_path|
        next if absolute_path == root.path

        name = File.basename absolute_path
        Find.prune if skipped? name

        paths << root.relative(absolute_path) if File.file?(absolute_path) && IssueFile.comic?(name)
      end

      paths.sort
    end

    private

    attr_reader :library

    def index = library.index

    def cleaner
      @cleaner ||= library.filename_cleaner
    end

    def scan_root root, counts
      known = index.files root: root.id
      found = comic_paths root

      index.transaction do
        found.each do |path|
          change = index_file root, path, known[path]
          counts[change] += 1 if change
        end

        (known.keys - found).each do |path|
          index.delete root: root.id, path: path
          counts[:removed] += 1
        end
      end

      index.scanned root: root.id, path: root.path, at: Time.now.utc.iso8601
    end

    # Reads the file into the index unless it's unchanged. Returns :added, :updated or nil.
    def index_file root, path, known
      absolute_path = root.absolute path
      size          = File.size absolute_path
      mtime         = File.mtime(absolute_path).to_f

      return nil if known && known[:size] == size && known[:mtime] == mtime

      index.save IssueFile.new(root:, path:, cleaner:).issue

      known ? :updated : :added
    end

    def skipped? name
      name.start_with?('.', '_longbox') || name == SCRIPTS_FOLDER
    end
  end
end
