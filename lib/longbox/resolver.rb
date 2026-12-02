module Longbox
  # Finds the issue a reference points at in the index, best match first: any metadata id
  # equal, then fingerprint and size equal, then root and path equal. Nil when it's missing.
  class Resolver
    def initialize index
      @index = index
    end

    def issue reference
      by_metadata_id(reference) || by_fingerprint(reference) || by_path(reference)
    end

    private

    attr_reader :index

    def by_metadata_id reference
      ids = reference.metadata_ids
      return nil if ids.empty?

      conditions = ids.keys.map { "#{it} = ?" }

      index.select("SELECT * FROM issues WHERE #{conditions.join ' OR '} ORDER BY id LIMIT 1", ids.values).first
    end

    def by_fingerprint reference
      return nil if reference.fingerprint.nil? || reference.size.nil?

      sql = 'SELECT * FROM issues WHERE fingerprint = ? AND size = ? ORDER BY id LIMIT 1'
      index.select(sql, [reference.fingerprint, reference.size]).first
    end

    def by_path reference
      return nil if reference.root.nil? || reference.path.nil?

      index.find root: reference.root, path: reference.path
    end
  end
end
