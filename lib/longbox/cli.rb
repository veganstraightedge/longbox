require 'thor'

module Longbox
  # The `longbox` command.
  class CLI < Thor
    DEFAULT_LIBRARY = File.join(Dir.home, 'Movies', 'Longbox').freeze

    LIST_KEYS   = %w[exceptions publishers tags].freeze
    ALIASES_KEY = 'publisher_aliases'.freeze
    VALUE_KEYS  = %w[filename_template inbox_root name organize publishers_root].freeze

    class_option :library, type: :string, desc: 'The library folder (default: here, $LONGBOX_LIBRARY, ~/Movies/Longbox)'

    def self.exit_on_failure? = true

    desc 'init [PATH]', 'Make a library folder: _longbox.yml, Inbox/ and Publishers/'
    def init path = nil
      folder = File.expand_path(path || options[:library] || Dir.pwd)
      Library.new(path: folder).init

      puts "Made a library in #{folder}"
    end

    desc 'scan', 'Build or refresh the index, and save covers (--no-covers to skip them)'
    method_option :covers, type: :boolean, default: true, desc: 'Save a 600 px cover for each new or changed issue'
    def scan
      result = Scanner.new(library:, covers: options[:covers]).scan

      puts "Added #{result.added}, updated #{result.updated}, removed #{result.removed}"
      puts "Unreachable: #{result.unreachable.join ', '}" if result.unreachable.any?
    end

    desc 'search QUERY…', 'Find issues, such as: publisher:Image writer:"Kelly Sue" saga'
    def search *query
      print_issues Search.new(library:).issues(query)
    end

    desc 'issues [QUERY…]', 'List issues'
    def issues *query
      print_issues Search.new(library:).issues(query)
    end

    desc 'publishers [QUERY…]', 'List publishers'
    def publishers *query
      Catalog.new(Search.new(library:).issues(query)).publishers.each do |publisher|
        puts "#{publisher.name || '(no publisher)'} (#{publisher.issue_count})"
      end
    end

    desc 'series [QUERY…]', 'List series'
    def series *query
      Catalog.new(Search.new(library:).issues(query)).series.each do |series|
        name   = [series.name, series.volume && format('v%02d', series.volume), series.year && "(#{series.year})"]
        issues = series.issue_count == 1 ? '1 issue' : "#{series.issue_count} issues"

        puts "#{series.publisher || '(no publisher)'}: #{name.compact.join ' '}, #{issues}"
      end
    end

    desc 'lists [new NAME | show NAME | add NAME FILE… | remove NAME INDEX | move NAME FROM TO | delete NAME | ' \
         'import FILE.cbl [--name NAME] | export NAME FILE.cbl]', 'Lists, and ComicRack reading lists (.cbl)'
    method_option :name, type: :string, desc: 'import: the List to make (default: the reading list name)'
    def lists action = nil, name = nil, *arguments
      lists = ReadingLists.new(library:)

      case action
      when nil      then lists.all.each { puts "#{it.name} (#{it.items.size})" }
      when 'add'    then add_to_list find_list(lists, name), arguments
      when 'delete' then find_list(lists, name).delete
      when 'export' then export_list find_list(lists, name), arguments.first
      when 'import' then import_list name
      when 'move'   then change_list(find_list(lists, name)) { it.move position(arguments[0]), position(arguments[1]) }
      when 'new'    then lists.create name
      when 'remove' then change_list(find_list(lists, name)) { it.remove position(arguments[0]) }
      when 'show'   then show_list find_list(lists, name)
      else
        raise Thor::Error, "Unknown lists action: #{action}"
      end
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'smart-lists [new NAME QUERY… | show NAME | delete NAME]', 'Smart lists (saved searches)'
    def smart_lists action = nil, name = nil, *query
      smart_lists = SmartLists.new(library:)

      case action
      when nil      then smart_lists.all.each { puts "#{it.name}: #{it.query}" }
      when 'delete' then find_smart_list(smart_lists, name).delete
      when 'new'    then smart_lists.create name.to_s, query: query.join(' ')
      when 'show'   then print_issues find_smart_list(smart_lists, name).issues
      else
        raise Thor::Error, "Unknown smart-lists action: #{action}"
      end
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'favorites [add FILE… | remove FILE…]', 'Favorite issues'
    def favorites action = nil, *files
      favorites = Favorites.new(library:)

      case action
      when nil      then show_references favorites.items
      when 'add'    then files.each { favorites.add issue_at(it).reference }
      when 'remove' then files.each { |file| remove_favorite favorites, file }
      else
        raise Thor::Error, "Unknown favorites action: #{action}"
      end

      favorites.save if action
    end

    desc 'organize', 'Rename and move files into Publishers/<Publisher>/<Series>/'
    method_option :dry_run, type: :boolean, desc: 'Print the moves without making them'
    def organize
      Scanner.new(library:).scan
      moves = Organizer.new(library:).organize(dry_run: options[:dry_run])

      puts 'Nothing to organize' if moves.empty?
      moves.each { puts "#{it.from.path} → #{it.to.path}#{note it.status}" }
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'import FILE…', 'Copy (or move) comics into the Inbox, then organize them'
    method_option :move, type: :boolean, desc: 'Move the files instead of copying them'
    def import *files
      Importer.new(library:).import(files, move: options[:move]).each do |result|
        puts "#{result.source} → #{result.path || '-'}#{note result.status}"
      end
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'watch DIR', 'Import comics that land in a folder, such as an *arr app\'s completed downloads, once they settle'
    method_option :move, type: :boolean, desc: 'Move the files instead of copying them'
    method_option :interval, type: :numeric, default: WatchFolder::DEFAULT_INTERVAL, desc: 'Seconds between looks'
    method_option :polls, type: :numeric, hide: true, desc: 'Stop after this many looks'
    def watch folder
      watcher = WatchFolder.new library:, folder:, move: options[:move]

      puts "Watching #{File.expand_path folder} every #{options[:interval]} seconds (Ctrl-C to stop)"
      $stdout.flush
      watcher.run interval: options[:interval], polls: options[:polls] do |results|
        results.each { puts "#{File.basename it.source} → #{it.path || '-'}#{note it.status}" }
        $stdout.flush
      end
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'in-progress', 'List the issues being read: past page 1, not read, most recently read first'
    def in_progress
      print_issues Progress.new(library:).in_progress
    end

    desc 'clean', 'Clean the names of the comics in the Inbox'
    method_option :dry_run, type: :boolean, desc: 'Print the new names without renaming'
    def clean
      renames = InboxCleaner.new(library:).clean(dry_run: options[:dry_run])

      puts 'Nothing to clean' if renames.empty?
      renames.each { puts "#{it.from} → #{it.to}#{note it.status}" }
      Scanner.new(library:).scan unless options[:dry_run]
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'doctor', 'Check for duplicates, missing ComicInfo.xml, non-.cbz files, unreadable archives and junk in names'
    method_option :deep, type: :boolean, desc: 'Open every archive to find unreadable ones (slow)'
    def doctor
      report = Doctor.new(library:).report(deep: options[:deep])

      section('Duplicates', report.duplicates) { |group| group.map(&:path).join "\n  " }
      section('Missing ComicInfo.xml', report.missing_metadata, &:path)
      section('Not .cbz', report.not_cbz, &:path)
      section('Unreadable', report.unreadable, &:path) if report.unreadable
      section('Suggested tags', report.suggested_tags, &:itself)
    end

    desc 'pending [apply [--force ID]]', 'Edits and moves queued while a content root was unreachable'
    method_option :force, type: :string,
                          desc: 'apply: apply this change even though its file changed since it was queued (by id)'
    def pending action = nil
      queue   = Pending.new(library:)
      entries = queue.entries
      return puts('Nothing pending') if entries.empty?

      case action
      when nil     then entries.each { puts "#{it.id}  #{it.created}  #{it.kind}  #{it.reference.path}#{pending_detail it}" }
      when 'apply' then apply_pending queue, entries
      else
        raise Thor::Error, "Unknown pending action: #{action}"
      end
    end

    desc 'metadata fetch|apply ISSUE…', 'Look issues up (by file or search query), or fill their blanks from a match'
    method_option :match, type: :string, desc: 'The match to apply (default: the best)'
    method_option :offline, type: :boolean, desc: 'Use only details already saved by comicinfo-local'
    def metadata action, *issue_arguments
      found_issues = issues_from issue_arguments
      local        = ComicInfo::Local.new
      metadata     = Metadata.new library:, local:, sources: options[:offline] ? [] : metadata_sources(local)

      found_issues.each do |issue|
        case action
        when 'apply' then apply_metadata metadata, issue
        when 'fetch' then fetch_metadata metadata, issue
        else
          raise Thor::Error, "Unknown metadata action: #{action}"
        end
      end

      metadata.warnings.uniq.each { warn it }
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'sources [list | add NAME --folder PATH | add NAME --opds URL | remove NAME | ' \
         'browse NAME [GROUP_ID] [--cursor C] | search QUERY… | download SOURCE ITEM_ID…]',
         'Comic sources in _longbox/sources.yml (OPDS logins go in ~/.config/longbox/credentials.yml)'
    method_option :folder, type: :string, desc: 'add: a folder of comic files'
    method_option :opds, type: :string, desc: 'add: an OPDS catalog URL'
    method_option :cursor, type: :string, desc: 'browse: where the page starts (a "next" cursor from before)'
    def sources action = 'list', *arguments
      sources = Sources.new(library:)

      case action
      when 'add'      then add_source sources, arguments.first
      when 'browse'   then browse_source sources, *arguments
      when 'download' then download_from_source sources, arguments
      when 'remove'   then sources.remove arguments.first.to_s
      when 'list'     then sources.all.each { puts "#{it.name} (#{it.kind}): #{it.location}" }
      when 'search'   then sources.search(arguments.join(' ')).each { puts "#{it.source}: #{it.item.id}" }
      else
        raise Thor::Error, "Unknown sources action: #{action}"
      end
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'serve', 'Serve the library as OPDS 1.2 (/opds) and 2.0 (/opds/v2), with Page Streaming'
    method_option :bind, type: :string, desc: 'The address to listen on (default 127.0.0.1; 0.0.0.0 for the LAN)'
    method_option :port, type: :numeric, desc: 'The port to listen on (default 8080)'
    method_option :user, type: :string, desc: 'Ask for HTTP Basic auth with this user (or LONGBOX_USER)'
    method_option :password, type: :string, desc: 'and this password (or LONGBOX_PASSWORD)'
    def serve
      service = OPDSService.new library:, bind: options[:bind], port: options[:port], user: options[:user],
                                password: options[:password]

      Scanner.new(library:).scan
      puts "Serving #{library.name} at #{service.url}#{' (HTTP Basic auth)' if service.auth?}"
      service.run
    end

    desc 'sync DESTINATION', 'Back the whole library up to another folder (adds and updates, never deletes)'
    def sync destination
      result = Sync.new(library:).sync(destination)

      puts "Copied #{result.copied}, updated #{result.updated}"
      puts "Unreachable: #{result.unreachable.join ', '}" if result.unreachable.any?
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc 'config [KEY [add|remove VALUE…] | KEY VALUE]', 'Show or change _longbox.yml settings'
    def config key = nil, action = nil, *values
      settings = library.config
      return puts(File.read(settings.path)) if key.nil?

      if action.nil?
        print_setting settings, key
      else
        change_setting settings, key, action, values
        settings.save
      end
    end

    desc 'version', 'Print the version'
    def version
      puts VERSION
    end

    private

    def library
      @library ||= begin
        found = Library.new path: library_path
        raise Thor::Error, "No library at #{found.path}. Make one with: longbox init" unless found.exist?

        found
      end
    end

    def library_path
      return options[:library] if options[:library]
      return Dir.pwd if File.exist? File.join(Dir.pwd, Config::FILENAME)

      ENV.fetch 'LONGBOX_LIBRARY', DEFAULT_LIBRARY
    end

    def print_issues issues
      several_roots = library.content_roots.size > 1
      reachable     = library.content_roots.select(&:reachable?).map(&:id)

      issues.each do |issue|
        name    = several_roots ? "#{issue.root}:#{issue.path}" : issue.path
        offline = reachable.include?(issue.root) ? '' : ' (offline)'

        puts "#{name}#{offline}"
      end
    end

    def find_list lists, name
      lists.find(name.to_s) || raise(Thor::Error, "No List named #{name}")
    end

    def change_list list
      yield list
      list.save
    end

    # A 1-based position from the command line, as a 0-based index
    def position text
      Integer(text) - 1
    rescue ArgumentError, TypeError
      raise Thor::Error, "Not a position: #{text}"
    end

    def add_to_list list, files
      files.each { list.add issue_at(it).reference }
      list.save
    end

    def import_list path
      raise Thor::Error, 'Usage: longbox lists import FILE.cbl [--name NAME]' if path.nil?

      imported = ComicRackList.new(library:).import path, name: options[:name]
      list     = imported.list

      puts "Made the List #{list.name}: #{list.items.size} books, #{imported.unresolved.size} not found"
      imported.unresolved.each { puts "  #{it}" }
    end

    def export_list list, path
      raise Thor::Error, 'Usage: longbox lists export NAME FILE.cbl' if path.nil?

      exported = ComicRackList.new(library:).export list, path
      puts "Wrote #{exported.written} books to #{path}, leaving out #{exported.left_out} missing"
    end

    def show_list list
      resolver = Resolver.new(library.index, library:)

      list.items.each.with_index(1) do |reference, number|
        issue = resolver.issue reference

        puts issue ? "#{number}. #{issue.path}" : "#{number}. #{reference.path} (missing)"
      end
    end

    def show_references references
      resolver = Resolver.new(library.index, library:)

      references.each do |reference|
        issue = resolver.issue reference

        puts issue ? issue.path : "#{reference.path} (missing)"
      end
    end

    def find_smart_list smart_lists, name
      smart_lists.find(name.to_s) || raise(Thor::Error, "No smart list named #{name}")
    end

    # Removes the favorite pointing at the file's issue
    def remove_favorite favorites, file
      reference = issue_at(file).reference
      favorite  = favorites.items.find { it.points_at? reference }
      raise Thor::Error, "#{file} isn't a favorite" if favorite.nil?

      favorites.remove favorite
    end

    def note status
      case status
      when :exists      then ' (skipped: already there)'
      when :duplicate   then ' (skipped: several files would get this name)'
      when :missing     then ' (skipped: missing)'
      when :not_a_comic then ' (skipped: not a comic)'
      when :planned     then ' (dry run)'
      when :queued      then ' (queued until its drive is back)'
      when :unreachable then ' (skipped: its drive is unplugged)'
      else ''
      end
    end

    # The issues at the arguments that are files, and those the rest find as a search query
    def issues_from arguments
      files, words = arguments.partition { File.file? it }
      issues = files.map { issue_at it }
      issues += Search.new(library:).issues(words) unless words.empty?
      raise Thor::Error, 'No issues given' if issues.empty?

      issues
    end

    def issue_at file
      absolute = File.expand_path file
      root     = library.content_roots.find { it.include? absolute }
      raise Thor::Error, "#{file} isn't in the library" if root.nil?

      relative = root.relative absolute
      library.index.find(root: root.id, path: relative) || IssueFile.new(root:, path: relative,
                                                                         cleaner: library.filename_cleaner).issue
    end

    def metadata_sources local
      credentials = Credentials.new
      sources     = []

      if credentials.metron_token
        sources << ComicInfo::Metron.new(token: credentials.metron_token, user_agent: USER_AGENT,
                                         recorder: local.recorder('metron'))
      end

      if credentials.comic_vine_api_key
        sources << ComicInfo::ComicVine.new(api_key: credentials.comic_vine_api_key, user_agent: USER_AGENT,
                                            recorder: local.recorder('comic_vine'))
      end

      sources << ComicInfo::GrandComicsDatabase.new(user_agent: USER_AGENT,
                                                    recorder:   local.recorder('grand_comics_database'))
    end

    def fetch_metadata metadata, issue
      puts issue.path
      matches = metadata.matches issue
      puts '  No matches' if matches.empty?
      matches.each { puts "  #{[it.id, it.heading, it.details].compact.join '  '}" }
    end

    def apply_metadata metadata, issue
      match_id = options[:match] || metadata.matches(issue).first&.id
      return puts("#{issue.path}: no match") if match_id.nil?

      results = metadata.apply issue, match_id: match_id
      puts "#{issue.path}: nothing to fill" if results.empty?
      results.each { puts "#{issue.path}: #{match_id}: #{it.status}: #{it.message}" }
    end

    def add_source sources, name
      usage = 'Usage: longbox sources add NAME --folder PATH or --opds URL'
      raise Thor::Error, usage if name.nil?

      if options[:folder]
        sources.add name:, kind: Sources::FOLDER, root: File.expand_path(options[:folder])
      elsif options[:opds]
        sources.add name:, kind: Sources::OPDS, url: options[:opds]
      else
        raise Thor::Error, usage
      end
    end

    # Groups, then items, each with its id and title, then the next page's cursor when there is one
    def browse_source sources, name = nil, group_id = nil
      raise Thor::Error, 'Usage: longbox sources browse NAME [GROUP_ID] [--cursor C]' if name.nil?

      listing = sources.browse name, group_id:, cursor: options[:cursor]

      listing.groups.each { puts "group  #{it.id}  #{it.title}" }
      listing.items.each { puts "item  #{it.id}  #{it.title}" }
      puts "next  #{listing.next_cursor}" if listing.next_cursor
    end

    def download_from_source sources, arguments
      name, *item_ids = arguments
      raise Thor::Error, 'Usage: longbox sources download SOURCE ITEM_ID…' if name.nil? || item_ids.empty?

      sources.download(name, item_ids).each do |result|
        puts "#{File.basename result.source} → #{result.path || '-'}#{note result.status}"
      end
    end

    # Every change, or with --force ID only that one, applied even though its file changed
    def apply_pending queue, entries
      forced = options[:force]
      return queue.apply.each { puts pending_result(it) } if forced.nil?

      entry = entries.find { it.id == forced } || raise(Thor::Error, "No pending change #{forced}")
      queue.apply(only: [entry], force: [entry.id]).each { puts pending_result(it) }
    end

    def pending_result result
      status = [result.status, result.conflict].compact.join ' '

      "#{result.entry.reference.path}: #{status}: #{result.message}"
    end

    def pending_detail entry
      entry.move? ? " → #{entry.destination&.path}" : " #{entry.changes}"
    end

    def section title, items
      puts "#{title} (#{items.size})"
      items.each { puts "  #{yield it}" }
    end

    def print_setting settings, key
      case key
      when 'exceptions'        then puts settings.exceptions
      when 'filename_template' then puts settings.filename_template
      when 'id'                then puts settings.id
      when 'inbox_root'        then puts settings.inbox_root
      when 'last_synced'       then puts settings.last_synced
      when 'name'              then puts settings.name
      when 'organize'          then puts settings.organize?
      when 'publishers'        then puts settings.publishers
      when 'publishers_root'   then puts settings.publishers_root
      when 'tags'              then puts settings.tags
      when 'version'           then puts settings.version
      when 'content_roots'
        settings.content_roots.each { puts "#{it[:id]}: #{it[:path]}" }
      when 'publisher_aliases'
        settings.publisher_aliases.each do |canonical, aliases|
          puts "#{canonical}:"
          Array(aliases).each { puts "  - #{it}" }
        end
      else
        raise Thor::Error, "Unknown key: #{key}"
      end
    end

    def change_setting settings, key, action, values
      if LIST_KEYS.include? key
        change_list_setting settings, key, action, values
      elsif key == ALIASES_KEY
        change_aliases settings, action, values
      elsif VALUE_KEYS.include? key
        set_value settings, key, action
      else
        raise Thor::Error, "#{key} can't be changed here"
      end
    end

    def change_list_setting settings, key, action, values
      current = case key
                when 'exceptions' then settings.exceptions
                when 'publishers' then settings.publishers
                when 'tags'       then settings.tags
                end
      squished = values.map { it.gsub(/\s+/, ' ').strip }.reject(&:empty?)

      changed = case action
                when 'add'    then (current + squished).uniq.sort_by(&:downcase)
                when 'remove' then current - squished
                else
                  raise Thor::Error, "Unknown action: #{action} (add or remove)"
                end

      case key
      when 'exceptions' then settings.exceptions = changed
      when 'publishers' then settings.publishers = changed
      when 'tags'       then settings.tags = changed
      end
    end

    def change_aliases settings, action, values
      aliases = settings.publisher_aliases.transform_values { Array(it).map(&:to_s) }

      case action
      when 'add'
        canonical, new_alias = values
        raise Thor::Error, 'Usage: longbox config publisher_aliases add CANONICAL ALIAS' if new_alias.nil?

        aliases[canonical] = (Array(aliases[canonical]) + [new_alias]).uniq.sort
      when 'remove'
        aliases.each_value { it.delete values.first }
        aliases.reject! { |_canonical, names| names.empty? }
      else
        raise Thor::Error, "Unknown action: #{action} (add or remove)"
      end

      settings.publisher_aliases = aliases.sort.to_h
    end

    def set_value settings, key, value
      case key
      when 'filename_template' then settings.filename_template = value
      when 'inbox_root'        then settings.inbox_root = value
      when 'name'              then settings.name = value
      when 'organize'          then settings.organize = value == 'true'
      when 'publishers_root'   then settings.publishers_root = value
      end
    end
  end
end
