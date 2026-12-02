require 'fileutils'

module Longbox
  # A library: a metadata root holding _longbox.yml and _longbox/, and the content roots it lists.
  class Library
    INBOX_FOLDER      = 'Inbox'.freeze
    PUBLISHERS_FOLDER = 'Publishers'.freeze
    STATE_FOLDER      = '_longbox'.freeze

    attr_reader :path

    # `data_home` is where indexes are kept, in longbox/<library id>/: by default
    # $XDG_DATA_HOME, or else ~/.local/share.
    def initialize path:, data_home: nil
      @path      = File.expand_path path
      @data_home = data_home
    end

    def data_home
      @data_home || ENV.fetch('XDG_DATA_HOME', nil) || File.join(Dir.home, '.local', 'share')
    end

    # The folder holding this library's index and covers.
    def index_folder
      config.save if id.nil?

      File.join data_home, 'longbox', id
    end

    def index
      @index ||= Index.new path: File.join(index_folder, Index::FILENAME)
    end

    def config
      @config ||= Config.new path: File.join(path, Config::FILENAME)
    end

    def exist? = File.exist? config.path

    def id = config.id
    def name = config.name

    def content_roots
      config.content_roots.map do |root|
        ContentRoot.new id: root[:id], path: File.expand_path(root[:path], path)
      end
    end

    def content_root id
      content_roots.find { it.id == id } || raise(Error, "No content root '#{id}' in #{config.path}")
    end

    def inbox_root      = content_root(config.inbox_root)
    def publishers_root = content_root(config.publishers_root)

    def inbox_path      = inbox_root.absolute(INBOX_FOLDER)
    def publishers_path = publishers_root.absolute(PUBLISHERS_FOLDER)

    # Cleans and reads file names with this library's rules.
    def filename_cleaner
      ComicInfo::FilenameCleaner.new exceptions:        config.exceptions,
                                     publisher_aliases: config.publisher_aliases,
                                     publishers:        config.publishers,
                                     tags:              config.tags
    end

    # Where originals go when a comic is converted to .cbz: the Trash (~/.Trash) when there is
    # one, or else _longbox/originals/.
    def originals_folder
      trash = File.join Dir.home, '.Trash'

      File.directory?(trash) && File.writable?(trash) ? trash : state_path('originals')
    end

    # A path inside _longbox/.
    def state_path(*parts) = File.join(path, STATE_FOLDER, *parts)

    # Writes _longbox.yml, and makes Inbox/ and Publishers/. Publisher folders already there
    # become the known publishers.
    def init
      raise Error, "#{path} is already a library" if exist?

      FileUtils.mkdir_p inbox_path
      FileUtils.mkdir_p publishers_path

      config.publishers = existing_publishers
      config.save
    end

    # Marks each reachable content root other than the metadata root as this library's,
    # and refreshes its backup of _longbox.yml and _longbox/.
    def refresh_content_roots
      config.save if id.nil?

      content_roots.each do |root|
        next unless root.reachable?
        next if root.path == path

        root.mark library_id: id
        root.back_up [config.path, state_path]
      end
    end

    private

    def existing_publishers
      Dir.children(publishers_path)
         .select { File.directory? File.join(publishers_path, it) }
         .reject { it.start_with? '.' }
         .sort
    end
  end
end
