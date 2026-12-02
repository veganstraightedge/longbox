require 'digest'

module Longbox
  # Identifies a comic file cheaply: the SHA-256 of its first and last 64 KiB,
  # or of the whole file when it's no bigger than both.
  class Fingerprint
    CHUNK_SIZE = 65_536

    def initialize path
      @path = path
    end

    def to_s
      size = File.size path
      return Digest::SHA256.file(path).hexdigest if size <= CHUNK_SIZE * 2

      File.open path, 'rb' do |file|
        digest = Digest::SHA256.new
        digest << file.read(CHUNK_SIZE)
        file.seek size - CHUNK_SIZE
        digest << file.read(CHUNK_SIZE)
        digest.hexdigest
      end
    end

    private

    attr_reader :path
  end
end
