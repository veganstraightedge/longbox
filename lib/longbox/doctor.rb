require 'comicbook'

module Longbox
  # Checks a library for trouble: duplicate files, issues without ComicInfo.xml, files that
  # aren't .cbz, archives that can't be read, and junk in Inbox file names worth adding to `tags`.
  class Doctor
    # In parentheses, brackets or braces, as Longbox's tags.rb script looked for them
    GROUPED = /\([^)]+\)|\[[^\]]+\]|\{[^}]+\}/

    # Groups that are details, not junk: a year, "(of 6)" and "(2 covers)"
    DETAILS = [/\A\(\d{4}\)\z/, /\A\(of \d+\)\z/i, /\A\(\d+ covers?\)\z/i].freeze

    Report = Data.define :duplicates, :missing_metadata, :not_cbz, :unreadable, :suggested_tags

    def initialize library:
      @library = library
    end

    # Everything but `unreadable` comes from the index. With `deep`, every reachable archive is
    # opened to find the unreadable ones; without, `unreadable` is nil (not checked).
    def report deep: false
      issues = library.index.issues

      Report.new(
        duplicates:       duplicates(issues),
        missing_metadata: issues.select { it.metadata_source == IssueFile::FILENAME },
        not_cbz:          issues.reject { it.format == 'cbz' },
        unreadable:       deep ? issues.reject { readable? it } : nil,
        suggested_tags:   suggested_tags(issues)
      )
    end

    private

    attr_reader :library

    def duplicates issues
      groups = issues.group_by { [it.fingerprint, it.size] }.values

      groups.select { it.size > 1 }
    end

    # Unreachable issues count as readable: there's nothing to check.
    def readable? issue
      root = library.content_root issue.root
      return true unless root.reachable?

      ComicBook.new(root.absolute(issue.path)).pages
      true
    rescue StandardError
      false
    end

    def suggested_tags issues
      inbox    = issues.select { it.root == library.inbox_root.id && it.path.start_with?("#{Library::INBOX_FOLDER}/") }
      known    = library.config.tags + library.config.exceptions
      patterns = inbox.flat_map { File.basename(it.path, '.*').scan GROUPED }

      patterns.uniq
              .reject { |pattern| DETAILS.any? { pattern.match? it } }
              .reject { |pattern| known.any? { it.casecmp? pattern } }
              .sort
    end
  end
end
