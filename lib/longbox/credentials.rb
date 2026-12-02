module Longbox
  # Keys for the metadata sources: from environment variables (METRON_TOKEN, COMIC_VINE_API_KEY),
  # or else ~/.config/longbox/credentials.yml, which only its owner may read (mode 600). Comic
  # sources' usernames and passwords are in that file too, under `sources:` by source name.
  # Never kept in the library folder.
  class Credentials
    attr_reader :path

    def initialize environment: ENV, path: nil
      @environment = environment
      @path        = path || File.join(Dir.home, '.config', 'longbox', 'credentials.yml')
    end

    def metron_token       = key('METRON_TOKEN', 'metron_token')
    def comic_vine_api_key = key('COMIC_VINE_API_KEY', 'comic_vine_api_key')

    # { password:, username: } for a comic source, from the file's `sources: {<name>: {username, password}}`,
    # or nil
    def source_login name
      login = (file['sources'] || {})[name]
      return nil unless login.is_a? Hash

      { password: login['password'].to_s, username: login['username'].to_s }
    end

    private

    attr_reader :environment

    def key variable, name
      value = environment[variable].to_s.strip
      return value unless value.empty?

      from_file = file[name].to_s.strip
      from_file.empty? ? nil : from_file
    end

    def file
      @file ||= begin
        if File.exist?(path) && File.stat(path).mode.anybits?(0o077)
          raise Error, "#{path} can be read by others. Run: chmod 600 #{path}"
        end

        YamlFile.new(path).read
      end
    end
  end
end
