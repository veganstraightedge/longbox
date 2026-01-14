require_relative 'lib/longbox/version'

Gem::Specification.new do |spec|
  spec.name    = 'longbox'
  spec.version = Longbox::VERSION
  spec.authors = ['Shane Becker']
  spec.email   = ['veganstraightedge@gmail.com']

  spec.summary     = 'Rubygem for managing comic book libraries'
  spec.description = 'Rubygem for managing comic book libraries'
  spec.homepage    = 'https://github.com/veganstraightedge/longbox'
  spec.license     = 'MIT'

  spec.required_ruby_version = '>= 4.0.0'

  # spec.metadata['allowed_push_host']     = "Set to your gem server 'https://example.com'"
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.metadata['homepage_uri']    = spec.homepage
  spec.metadata['source_code_uri'] = 'https://github.com/veganstraightedge/longbox'
  spec.metadata['changelog_uri']   = 'https://github.com/veganstraightedge/longbox/blob/main/CHANGELOG.md'

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore .rspec spec/ .github/ .rubocop.yml])
    end
  end
  spec.bindir = 'exe'
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  # Uncomment to register a new dependency of your gem
  spec.add_dependency 'comicbook', '~> 0.1'
  spec.add_dependency 'comicinfo', '~> 2.0'

  # For more information and examples about making a new gem, check out our
  # guide at: https://bundler.io/guides/creating_gem.html
end
