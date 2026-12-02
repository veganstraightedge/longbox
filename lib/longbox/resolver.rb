module Longbox
  # Finds the issue a reference points at in the index, best match first: any metadata id
  # equal, then fingerprint and size equal, then root and path equal. Nil when it's missing.
  #
  # When several files match (the same comic twice), the first by root and path is taken, or,
  # given the library, the first whose file is reachable, else the first.
  class Resolver
    def initialize index, library: nil
      @index   = index
      @library = library
    end

    def issue reference
      by_metadata_id(reference) || by_fingerprint(reference) || by_path(reference)
    end

    # The first reachable of these issues (by root and path), else the first
    def first_reachable issues
      ordered = issues.sort_by { [it.root, it.path] }
      return ordered.first if library.nil?

      ordered.find { reachable? it } || ordered.first
    end

    private

    attr_reader :index, :library

    def by_metadata_id reference
      ids = reference.metadata_ids
      return nil if ids.empty?

      conditions = ids.keys.map { "#{it} = ?" }

      first_reachable index.select("SELECT * FROM issues WHERE #{conditions.join ' OR '}", ids.values)
    end

    def by_fingerprint reference
      return nil if reference.fingerprint.nil? || reference.size.nil?

      sql = 'SELECT * FROM issues WHERE fingerprint = ? AND size = ?'
      first_reachable index.select(sql, [reference.fingerprint, reference.size])
    end

    def by_path reference
      return nil if reference.root.nil? || reference.path.nil?

      index.find root: reference.root, path: reference.path
    end

    def reachable? issue
      root = library.content_root issue.root

      root.reachable? && File.exist?(root.absolute(issue.path))
    end
  end
end
