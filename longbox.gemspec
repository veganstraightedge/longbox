require_relative 'lib/longbox/version'

Gem::Specification.new do |spec|
  spec.name    = 'longbox'
  spec.version = Longbox::VERSION
  spec.authors = ['Shane Becker']
  spec.email   = ['veganstraightedge@gmail.com']

  spec.summary     = 'Manages a comic library kept as plain folders: organize, index, search, Lists and sync'
  spec.description = <<~DESCRIPTION
    The library and command line tool behind Longbox. A library is a plain folder of comic files
    and their ComicInfo.xml, plus Longbox's own state as YAML beside them. It scans them into a
    SQLite index that keeps working while a content drive is unplugged, searches it, keeps Lists,
    favorites and reading progress, organizes files into Publishers/<Publisher>/<Series>/, and
    backs the whole library up to another drive.
  DESCRIPTION

  spec.homepage = 'https://github.com/veganstraightedge/longbox'
  spec.license  = 'MIT'

  spec.required_ruby_version = '>= 4.0.10'

  spec.metadata['allowed_push_host'] = 'https://rubygems.org'
  spec.metadata['homepage_uri']      = spec.homepage
  spec.metadata['source_code_uri']   = 'https://github.com/veganstraightedge/longbox'
  spec.metadata['changelog_uri']     = 'https://github.com/veganstraightedge/longbox/blob/main/CHANGELOG.md'

  spec.metadata['rubygems_mfa_required'] = 'true'

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename __FILE__

  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |file|
      ignored_files = %w[
        bin/
        Gemfile
        .gitignore
        .rspec
        script/
        spec/
        .github/
        .rubocop.yml
        .rubocop_todo.yml
      ]

      (file == gemspec) || file.start_with?(*ignored_files)
    end
  end

  spec.executables   = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']
  spec.bindir        = 'exe'

  # Runtime dependencies
  spec.add_dependency 'comicbook', '>= 0.5'
  spec.add_dependency 'comicbook_source', '>= 0.1'
  spec.add_dependency 'comicbook_source-opds', '>= 0.1'
  spec.add_dependency 'comicinfo', '>= 2.3'
  spec.add_dependency 'comicinfo-local', '>= 0.1'
  spec.add_dependency 'opds-feed', '>= 0.1'
  spec.add_dependency 'puma', '>= 8.1'
  spec.add_dependency 'rack', '>= 3.2'
  spec.add_dependency 'sqlite3', '>= 2.10'
  spec.add_dependency 'thor', '>= 1.5'
end
