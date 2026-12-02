require 'fileutils'

module Longbox
  # Brings comic files into a library's Inbox/, copied or moved, then organizes them when the
  # library is kept organized.
  #
  # A .cbr is converted to .cbz on the way in, since RAR can't be written. Other formats come in
  # as they are.
  class Importer
    CONVERTED = %w[.cbr].freeze

    # status is :imported, :exists, :missing or :not_a_comic. `path` is where the comic ended
    # up, relative to its root, once imported.
    Result = Data.define :source, :status, :path

    def initialize library:
      @library = library
    end

    def import sources, move: false
      root = library.inbox_root
      raise Error, "The Inbox isn't reachable: #{library.inbox_path}" unless root.reachable?

      results = sources.map { import_file it, root:, move: }
      imported = results.select { it.status == :imported }
      return results if imported.empty?

      Scanner.new(library:).scan
      return results unless library.config.organize?

      organized(results, root:)
    end

    private

    attr_reader :library

    def import_file source, root:, move:
      return Result.new(source:, status: :missing, path: nil) unless File.file? source
      return Result.new(source:, status: :not_a_comic, path: nil) unless IssueFile.comic? source

      path   = inbox_path_for source
      target = root.absolute path
      return Result.new(source:, status: :exists, path:) if File.exist? target

      FileUtils.mkdir_p File.dirname(target)
      bring_in source, target, move: move

      Result.new(source:, status: :imported, path:)
    end

    def inbox_path_for source
      extension = File.extname source
      extension = '.cbz' if CONVERTED.include? extension.downcase

      "#{Library::INBOX_FOLDER}/#{File.basename(source, '.*')}#{extension}"
    end

    def bring_in source, target, move:
      if CONVERTED.include? File.extname(source).downcase
        CbzConverter.new(source).convert to: target
        move_aside source if move
      elsif move
        FileUtils.mv source, target
      else
        FileUtils.cp source, target
      end
    end

    def move_aside source
      FileUtils.mkdir_p library.originals_folder
      FileUtils.mv source, File.join(library.originals_folder, File.basename(source))
    end

    # The results with each imported comic's path after organizing
    def organized results, root:
      issues = results.select { it.status == :imported }.filter_map { library.index.find root: root.id, path: it.path }
      moves  = Organizer.new(library:).organize(issues:).select { it.status == :moved }

      results.map do |result|
        move = moves.find { it.from.root == root.id && it.from.path == result.path }

        move ? result.with(path: move.to.path) : result
      end
    end
  end
end
