require 'fileutils'
require 'find'

module Longbox
  # Brings a library's index up to date with the comic files in its reachable content roots.
  #
  # Only files whose size or modified time changed are read again. Issues of unreachable roots
  # are left as they are, so they can still be browsed and searched.
  class Scanner
    SCRIPTS_FOLDER = 'Scripts'.freeze

    # How many files are written to the index in each transaction
    BATCH_SIZE = 200

    Result = Data.define :added, :updated, :removed, :unreachable

    # With `covers`, each new or changed issue's cover is saved beside the index as
    # covers/<fingerprint>.jpg, 600 px on its longest side, unless it's there already.
    def initialize library:, covers: true
      @library = library
      @covers  = covers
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

      remove_gone_covers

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

    attr_reader :library, :covers

    def index = library.index

    def cleaner
      @cleaner ||= library.filename_cleaner
    end

    def scan_root root, counts
      known = index.files root: root.id
      found = comic_paths root
      gone  = known.keys - found

      # A gone file's added time, by fingerprint and size, for when it was only renamed or moved
      moved_added = gone.to_h { [[known[it][:fingerprint], known[it][:size]], known[it][:added]] }

      # Committed a batch at a time, so a long scan's work is kept as it goes
      found.each_slice(BATCH_SIZE) do |batch|
        index.transaction do
          batch.each do |path|
            change = index_file(root, path, known[path], moved_added:)
            counts[change] += 1 if change
          end
        end
      end

      gone.each_slice(BATCH_SIZE) do |batch|
        index.transaction do
          batch.each { index.delete root: root.id, path: it }
        end
        counts[:removed] += batch.size
      end

      index.scanned root: root.id, path: root.path, at: Time.now.utc.iso8601
    end

    # Reads the file into the index unless it's unchanged. Returns :added, :updated or nil.
    def index_file root, path, known, moved_added:
      absolute_path = root.absolute path
      size          = File.size absolute_path
      mtime         = File.mtime(absolute_path).to_f

      return nil if known && known[:size] == size && known[:mtime] == mtime

      issue = IssueFile.new(root:, path:, cleaner:).issue
      issue = issue.with(added: moved_added[[issue.fingerprint, issue.size]]) if known.nil?
      index.save issue
      save_cover issue if covers

      known ? :updated : :added
    end

    # Removes the saved covers of files no longer in the index: gone from reachable roots, since
    # unreachable roots' issues stay indexed, and so keep theirs
    def remove_gone_covers
      folder = File.join library.index_folder, IssueImages::COVERS_FOLDER
      return unless Dir.exist? folder

      kept = index.fingerprints.to_set { "#{it}.jpg" }
      Dir.children(folder).each do |name|
        File.delete File.join(folder, name) if name.end_with?('.jpg') && !kept.include?(name)
      end
    end

    def save_cover issue
      images = IssueImages.new(library:, issue:)
      return if File.exist? images.cover_path

      cover = images.cover
      return if cover.nil?

      FileUtils.mkdir_p File.dirname(images.cover_path)
      File.binwrite images.cover_path, cover.data
    end

    def skipped? name
      name.start_with?('.', '_longbox') || name == SCRIPTS_FOLDER
    end
  end
end
