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
  end
end
