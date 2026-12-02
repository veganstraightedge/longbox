require 'comicinfo'
require 'fileutils'

module Longbox
  # Keeps a library organized: each issue at
  # <publishers root>/Publishers/<Publisher>/<Series folder>/<file name>, or, with no publisher,
  # <inbox root>/Inbox/<Series folder>/<file name>.
  #
  # - The file name is the library's filename_template filled from the issue.
  # - The series folder is the file name without the number token, with the year of the first
  #   issue in that series and volume.
  # - The publisher is canonicalized through publisher_aliases. An issue with none gets the one
  #   PublisherLearner finds, if any.
  # - An issue with no series isn't moved, nor is one whose destination exists.
  # - A move into an unreachable root is queued in Pending.
  class Organizer
    NUMBER_TOKEN = /\{number(?::\d{1,2})?\}/

    # status is :planned (a dry run), :moved, :queued, :exists or :unreachable. `from` and `to`
    # are References with a root and path.
    Move = Data.define :issue, :from, :to, :status

    def initialize library:
      @library = library
    end

    # Moves every indexed issue that isn't where it belongs, or with dry_run, only says so.
    # `issues` limits it to some issues.
    def organize dry_run: false, issues: library.index.issues
      raise Error, "organize is off for #{library.path}" unless library.config.organize?

      planned = []

      issues.filter_map do |issue|
        to = destination issue
        next if to.nil? || (to.root == issue.root && to.path == issue.path)

        from   = Reference.new root: issue.root, path: issue.path
        status = move issue, to, dry_run:, planned: planned
        planned << [to.root, to.path]

        Move.new(issue:, from:, to:, status:)
      end
    end

    # Where the issue belongs, as a Reference with a root and path, or nil for an issue with no series.
    def destination issue
      return nil if issue.series.nil?

      publisher = publisher_names.canonical(issue.publisher) ||
                  publisher_learner.publisher(series_folder: series_folder(issue), file_name: issue.file_name)
      named     = issue.with publisher: publisher
      file_name = "#{ComicInfo::FilenameTemplate.new(template).filename(named)}#{File.extname issue.path}"
      folder    = series_folder named

      if publisher
        Reference.new root: library.publishers_root.id,
                      path: [Library::PUBLISHERS_FOLDER, safe(publisher), folder, file_name].join('/')
      else
        Reference.new root: library.inbox_root.id, path: [Library::INBOX_FOLDER, folder, file_name].join('/')
      end
    end

    private

    attr_reader :library

    def template = library.config.filename_template

    def publisher_learner
      @publisher_learner ||= PublisherLearner.new library:
    end

    def publisher_names
      @publisher_names ||= PublisherNames.new publishers: library.config.publishers,
                                              aliases:    library.config.publisher_aliases
    end

    # The file name template without its number, filled with the year of the first issue in the series and volume
    def series_folder issue
      folder_template = template.gsub NUMBER_TOKEN, ''
      first_year      = first_years[[issue.series, issue.volume]] || issue.year

      ComicInfo::FilenameTemplate.new(folder_template).filename issue.with(year: first_year)
    end

    def first_years
      @first_years ||= library.index.first_years
    end

    def safe(name) = name.tr('/:', '-')

    # Already indexed there, or planned for another issue in this run
    def taken? to, planned:
      planned.include?([to.root, to.path]) || !library.index.find(root: to.root, path: to.path).nil?
    end

    def move issue, to, dry_run:, planned:
      source_root      = library.content_root issue.root
      destination_root = library.content_root to.root
      return :unreachable unless source_root.reachable?

      source = source_root.absolute issue.path
      return :unreachable unless File.exist? source

      return :exists if taken?(to, planned:)

      if destination_root.reachable?
        return :exists if File.exist? destination_root.absolute(to.path)
        return :planned if dry_run

        target = destination_root.absolute to.path

        move_file(source, target, issue:, to:)
        :moved
      else
        return :planned if dry_run

        Pending.new(library:).queue_move issue, destination: to
        :queued
      end
    end

    def move_file source, target, issue:, to:
      FileUtils.mkdir_p File.dirname(target)
      FileUtils.mv source, target
      remove_empty_folders File.dirname(source), library.content_root(issue.root)

      moved = IssueFile.new(root: library.content_root(to.root), path: to.path, cleaner: library.filename_cleaner).issue
      moved = moved.with(added: issue.added)
      library.index.delete root: issue.root, path: issue.path
      library.index.save moved
      ReferenceUpdater.new(library:).moved from: issue.reference, to: moved.reference
    end

    # Removes the folder and its parents while they're empty, stopping at Inbox/ and Publishers/.
    def remove_empty_folders folder, root
      kept = [root.path, root.absolute(Library::INBOX_FOLDER), root.absolute(Library::PUBLISHERS_FOLDER)]

      while root.include?(folder) && !kept.include?(folder) && Dir.empty?(folder)
        Dir.rmdir folder
        folder = File.dirname folder
      end
    end
  end
end
