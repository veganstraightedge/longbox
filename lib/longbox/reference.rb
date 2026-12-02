module Longbox
  # Points at an issue from Lists, favorites, progress and pending entries, with several clues
  # so it survives renames and moves: metadata ids, fingerprint and size, and root and path.
  Reference = Data.define :comic_vine, :fingerprint, :gcd, :metron, :path, :root, :size do
    def initialize comic_vine: nil, fingerprint: nil, gcd: nil, metron: nil, path: nil, root: nil, size: nil
      super
    end

    def self.from_yaml mapping
      new(
        comic_vine:  mapping['comic_vine']&.to_s,
        fingerprint: mapping['fingerprint'],
        gcd:         mapping['gcd']&.to_s,
        metron:      mapping['metron']&.to_s,
        path:        mapping['path'],
        root:        mapping['root'],
        size:        mapping['size']
      )
    end

    # A mapping for YAML, in the format's key order, without empty keys.
    def to_yaml
      {
        'root'        => root,
        'path'        => path,
        'size'        => size,
        'fingerprint' => fingerprint,
        'metron'      => metron,
        'comic_vine'  => comic_vine,
        'gcd'         => gcd
      }.reject { |_key, value| value.nil? || value.to_s.empty? }
    end

    def metadata_ids = { comic_vine:, gcd:, metron: }.compact

    # Whether this and another reference point at the same issue: a metadata id equal,
    # or fingerprint and size equal, or root and path equal.
    def points_at? other
      shared_ids = metadata_ids.keys & other.metadata_ids.keys
      return true if shared_ids.any? { metadata_ids[it] == other.metadata_ids[it] }
      return true if fingerprint && size && fingerprint == other.fingerprint && size == other.size

      !root.nil? && !path.nil? && root == other.root && path == other.path
    end
  end
end
