require 'fileutils'
require 'securerandom'

module Longbox
  # Edits and moves queued while a content root is unreachable, in _longbox/pending/.
  #
  # There's one entry per issue and kind: queueing another edit merges its changes in, and
  # another move replaces the destination. Entries are applied oldest first, once their roots
  # are reachable. An entry whose file changed since it was queued (its fingerprint no longer
  # matches) is a conflict: it's kept and reported, never applied. Once an edit is written, the
  # issue is organized for its new details when the library is kept organized.
  class Pending
    FOLDER = 'pending'.freeze

    # status is :applied, :conflict or :waiting. A conflict says why: :missing (the issue can't
    # be found), :changed (its file changed since it was queued) or :exists (a move's destination).
    Result = Data.define :entry, :status, :message, :conflict do
      def initialize entry:, status:, message:, conflict: nil
        super
      end
    end

    def initialize library:
      @library = library
    end

    def entries
      paths = Dir.glob File.join(folder, '*.yml')

      paths.map { PendingEntry.new path: it }.sort_by { [it.created.to_s, it.id] }
    end

    def queue_edit issue, changes:
      entry = existing(PendingEntry::EDIT, issue) || new_entry(PendingEntry::EDIT, issue)
      entry.changes = entry.changes.merge(changes)
      entry.save

      entry
    end

    def queue_move issue, destination:
      entry = existing(PendingEntry::MOVE, issue) || new_entry(PendingEntry::MOVE, issue)
      entry.destination = destination
      entry.save

      entry
    end

    # Applies every entry it can (or only these), oldest first, and returns a Result for each.
    #
    # The entries with ids in `force` are applied even when their file changed since they were
    # queued. A taken destination is still never overwritten, and a missing issue can't be forced.
    def apply only: nil, force: []
      (only || entries).map(&:path).map do |path|
        # Read again, since applying an earlier entry may have changed this one
        entry  = PendingEntry.new(path:)
        result = apply_entry entry, forced: force.include?(entry.id)
        entry.delete if result.status == :applied

        result
      end
    end

    private

    attr_reader :library

    def folder = library.state_path(FOLDER)
    def index = library.index

    def existing kind, issue
      entries.find { it.kind == kind && it.reference.points_at?(issue.reference) }
    end

    def new_entry kind, issue
      entry = PendingEntry.new path: File.join(folder, "#{SecureRandom.uuid}.yml")
      entry.created   = Timestamp.now
      entry.kind      = kind
      entry.reference = issue.reference

      entry
    end

    def apply_entry entry, forced:
      issue = Resolver.new(index, library:).issue entry.reference
      return Result.new(entry:, status: :conflict, conflict: :missing, message: 'The comic is missing') if issue.nil?

      root = library.content_root issue.root
      return waiting(entry, root) unless root.reachable?

      file = root.absolute issue.path
      return Result.new(entry:, status: :conflict, conflict: :missing, message: "#{file} is missing") unless File.exist? file
      return changed(entry, file) if !forced && changed_since_queued?(entry, file)

      if entry.move?
        apply_move entry, issue
      else
        apply_edit entry, issue, root
      end
    end

    def apply_move entry, issue
      destination_root = library.content_root entry.destination.root
      return waiting(entry, destination_root) unless destination_root.reachable?

      source = library.content_root(issue.root).absolute issue.path
      target = destination_root.absolute entry.destination.path
      if File.exist? target
        return Result.new(entry:, status: :conflict, conflict: :exists,
                          message: "#{target} already exists")
      end

      FileUtils.mkdir_p File.dirname(target)
      FileUtils.mv source, target
      reindex issue, root: destination_root, path: entry.destination.path

      Result.new(entry:, status: :applied, message: "Moved to #{target}")
    end

    def apply_edit entry, issue, root
      writer = ComicInfoWriter.new path: root.absolute(issue.path), originals: library.originals_folder
      edited = writer.write ComicInfoEdit.new(entry.changes)
      update = reindex issue, root:, path: root.relative(edited)
      Organizer.new(library:).organize(issues: [update]) if library.config.organize?

      Result.new(entry:, status: :applied, message: "Edited #{edited}")
    end

    # Replaces the issue in the index with the file now at root and path, and points later
    # entries for the issue at it.
    def reindex issue, root:, path:
      index.delete root: issue.root, path: issue.path
      updated = IssueFile.new(root:, path:, cleaner: library.filename_cleaner).issue.with(added: issue.added)
      index.save updated
      ReferenceUpdater.new(library:).moved from: issue.reference, to: updated.reference

      entries.each do |later|
        next unless later.reference.points_at? issue.reference

        later.reference = updated.reference
        later.save
      end

      updated
    end

    def changed_since_queued? entry, file
      entry.reference.fingerprint && Fingerprint.new(file).to_s != entry.reference.fingerprint
    end

    def waiting entry, root
      Result.new(entry:, status: :waiting, message: "Waiting for #{root.path} (#{root.id})")
    end

    def changed entry, file
      Result.new(entry:, status: :conflict, conflict: :changed, message: "#{file} changed since this was queued")
    end
  end
end
