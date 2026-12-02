require 'uri'

module Longbox
  # The Metron, Comic Vine and Grand Comics Database issue ids in an issue's web links.
  class MetadataIds
    COMIC_VINE_ISSUE_PREFIX = '4000-'.freeze

    def initialize links
      @links = links
    end

    # { comic_vine:, gcd:, metron: }, leaving out any not found.
    def to_h
      ids = {}

      links.each do |link|
        uri = parse link
        next if uri.nil?

        host     = uri.host.to_s.downcase.delete_prefix 'www.'
        segments = uri.path.split('/').reject(&:empty?)

        case host
        when 'comicvine.gamespot.com' then ids[:comic_vine] ||= comic_vine_id segments
        when 'comics.org'             then ids[:gcd] ||= issue_id segments
        when 'metron.cloud'           then ids[:metron] ||= issue_id segments
        end
      end

      ids.compact.sort.to_h
    end

    private

    attr_reader :links

    def parse link
      with_scheme = link.include?('://') ? link : "https://#{link}"

      URI.parse with_scheme
    rescue URI::InvalidURIError
      nil
    end

    # /issue/<id>/
    def issue_id segments
      return nil unless segments.size >= 2 && segments[0] == 'issue'

      segments[1]
    end

    # /<name>/4000-<id>/
    def comic_vine_id segments
      segment = segments.find { it.start_with? COMIC_VINE_ISSUE_PREFIX }

      segment&.delete_prefix COMIC_VINE_ISSUE_PREFIX
    end
  end
end
