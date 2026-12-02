require 'find'

module Longbox
  # Cleans the names of the comics in a library's Inbox/ (and folders in it) with comicinfo's
  # FilenameCleaner and the library's rules, as Longbox's issues.rb script did.
  #
  # A name that's taken, or that several files would get, is skipped and reported.
  class InboxCleaner
    # status is :planned (a dry run), :renamed, :exists or :duplicate. `from` and `to` are paths
    # relative to the inbox root.
    Rename = Data.define :from, :to, :status

    def initialize library:
      @library = library
    end

    def clean dry_run: false
      root = library.inbox_root
      raise Error, "The Inbox isn't reachable: #{library.inbox_path}" unless root.reachable?

      planned = renames root
      counts  = planned.map(&:last).tally

      planned.map do |from, to|
        status = rename root, from, to, duplicate: counts[to] > 1, dry_run: dry_run

        Rename.new(from:, to:, status:)
      end
    end

    private

    attr_reader :library

    # [from, to] for each comic whose clean name differs, by path relative to the root
    def renames root
      comic_paths(root).filter_map do |path|
        extension = File.extname path
        cleaned   = "#{cleaner.clean File.basename(path, extension)}#{extension}"
        folder    = File.dirname path
        to        = folder == '.' ? cleaned : File.join(folder, cleaned)

        [path, to] unless to == path
      end
    end

    def rename root, from, to, duplicate:, dry_run:
      return :duplicate if duplicate
      # A name that differs only in case is the same file on a case-insensitive volume
      return :exists if File.exist?(root.absolute(to)) && !to.casecmp?(from)
      return :planned if dry_run

      File.rename root.absolute(from), root.absolute(to)
      point_references root, from, to
      :renamed
    end

    def comic_paths root
      paths = []

      Find.find library.inbox_path do |path|
        Find.prune if path != library.inbox_path && File.basename(path).start_with?('.')

        paths << root.relative(path) if File.file?(path) && IssueFile.comic?(path)
      end

      paths.sort
    end

    def cleaner
      @cleaner ||= library.filename_cleaner
    end

    # Points Lists, favorites and progress at the new name, keeping the indexed issue's other clues
    def point_references root, from, to
      indexed  = library.index.find root: root.id, path: from
      previous = indexed ? indexed.reference : Reference.new(root: root.id, path: from)

      ReferenceUpdater.new(library:).moved from: previous, to: previous.with(path: to)
    end
  end
end
