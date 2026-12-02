module Longbox
  # Runs the OPDS server on Puma.
  #
  # It listens on 127.0.0.1:8080 unless told otherwise; bind 0.0.0.0 to serve the LAN. With a
  # user and password (given, or LONGBOX_USER and LONGBOX_PASSWORD), it asks for HTTP Basic auth.
  class OPDSService
    DEFAULT_BIND = '127.0.0.1'.freeze
    DEFAULT_PORT = 8080

    attr_reader :bind, :port

    def initialize library:, bind: nil, port: nil, user: nil, password: nil, environment: ENV
      @library  = library
      @bind     = bind || DEFAULT_BIND
      @port     = (port || DEFAULT_PORT).to_i
      @user     = present(user) || present(environment['LONGBOX_USER'])
      @password = present(password) || present(environment['LONGBOX_PASSWORD'])
    end

    def url = "http://#{bind}:#{port}#{OPDSCatalog::ATOM_PREFIX}"

    def auth? = !user.nil? && !password.nil?

    def app
      @app ||= OPDSServer.new(library:).to_app(user:, password:)
    end

    # Serves until stopped (Ctrl-C)
    def run
      require 'puma'
      require 'puma/configuration'
      require 'puma/launcher'

      served = app
      config = Puma::Configuration.new do |settings|
        settings.bind "tcp://#{bind}:#{port}"
        settings.app served
        settings.environment 'production'
        settings.threads 1, 8
        settings.quiet
      end

      Puma::Launcher.new(config).run
    end

    private

    attr_reader :library, :user, :password

    def present(value) = value.to_s.empty? ? nil : value.to_s
  end
end
