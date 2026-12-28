# frozen_string_literal: true

require_relative "test_helper"

class HostAuthorization < Minitest::Test
  describe "in development environment" do
    setup do
      Sinatra::Base.set :environment, :development
    end

    %w[
      127.0.0.1
      127.0.0.1:3000
      [::1]
      [::1]:3000
      localhost
      localhost:3000
      foo.localhost
      foo.test
    ].each do |development_host|
      it "allows a host like '#{development_host}'" do
        mock_app do
          get("/") { "OK" }
        end

        headers = { "HTTP_HOST" => development_host }
        request = Rack::MockRequest.new(@app)
        response = request.get("/", headers)

        assert_equal 200, response.status
        assert_equal "OK", response.body
      end
    end

    it "stops non-development hosts by default" do
      mock_app { get("/") { "OK" } }

      get "/", {}, { "HTTP_HOST" => "example.com" }

      assert_equal 403, response.status
      assert body.start_with?("Host not permitted: example.com")
    end

    it "tells how to permit a blocked host" do
      mock_app { get("/") { "OK" } }

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app:443" }

      assert_equal 403, response.status
      assert_includes body, %(permit_hosts "abc123.ngrok-free.app")
      assert_includes body, "configure :development do"
      assert_includes body, "disable :host_authorization"
    end

    it "names the forwarded host when that is the one blocked" do
      mock_app { get("/") { "OK" } }

      get "/", {}, { "HTTP_HOST" => "localhost", "HTTP_X_FORWARDED_HOST" => "evil.example" }

      assert_equal 403, response.status
      assert_includes body, %(permit_hosts "evil.example")
    end

    it "does not suggest permitting a host that is not a valid hostname" do
      mock_app { get("/") { "OK" } }

      get "/", {}, { "HTTP_HOST" => "localhost", "HTTP_X_FORWARDED_HOST" => "<script>.example" }

      assert_equal 403, response.status
      assert_equal "Host not permitted", body
    end

    it "keeps a configured message instead of the hint" do
      mock_app do
        set :host_authorization, { permitted_hosts: ["localhost"], message: "Nope" }
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "example.com" }

      assert_equal 403, response.status
      assert_equal "Nope", body
    end

    it "permits extra hosts with permit_hosts, keeping the development defaults" do
      mock_app do
        permit_hosts "abc123.ngrok-free.app", ".example.org"
        get("/") { "OK" }
      end

      %w[localhost foo.test 127.0.0.1 abc123.ngrok-free.app www.example.org].each do |host|
        get "/", {}, { "HTTP_HOST" => host }
        assert_equal 200, response.status, "expected #{host} to be permitted"
      end

      get "/", {}, { "HTTP_HOST" => "example.com" }
      assert_equal 403, response.status
    end

    it "allows any host when protection is disabled" do
      mock_app do
        disable :protection
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app" }

      assert_equal 200, response.status
      assert_equal "OK", body
    end

    it "restores the defaults with enable :host_authorization" do
      mock_app do
        disable :host_authorization
        enable :host_authorization
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "localhost" }
      assert_equal 200, response.status

      get "/", {}, { "HTTP_HOST" => "example.com" }
      assert_equal 403, response.status
    end

    it "keeps hosts from permit_hosts in effect when protection is disabled" do
      mock_app do
        disable :protection
        permit_hosts "abc123.ngrok-free.app"
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app" }
      assert_equal 200, response.status

      get "/", {}, { "HTTP_HOST" => "example.com" }
      assert_equal 403, response.status
    end

    it "refuses host types it cannot match" do
      error = assert_raises(ArgumentError) do
        mock_app { permit_hosts(/\.example\.com\z/) }
      end
      assert_includes error.message, "/\\.example\\.com\\z/"
    end

    it "picks up the environment when building the app, not when permit_hosts is called" do
      mock_app do
        permit_hosts "abc123.ngrok-free.app"
        set :environment, :production
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app" }
      assert_equal 200, response.status

      get "/", {}, { "HTTP_HOST" => "localhost" } # development defaults must not leak into production
      assert_equal 403, response.status
      assert_equal "Host not permitted", body
    end

    it "allows any host when host_authorization is disabled" do
      mock_app do
        disable :host_authorization
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app" }

      assert_equal 200, response.status
      assert_equal "OK", body
    end

    it "allows any host when host_authorization is excepted from protection" do
      mock_app do
        set :protection, except: [:path_traversal, :host_authorization]
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app" }

      assert_equal 200, response.status
      assert_equal "OK", body
    end

    it "still stops hosts when other protections are excepted" do
      mock_app do
        set :protection, except: :path_traversal
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "abc123.ngrok-free.app" }

      assert_equal 403, response.status
    end

    it "allows any requests when no permitted hosts are specified" do
      mock_app do
        set :host_authorization, { permitted_hosts: [] }
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "example.com" }

      assert_equal 200, response.status
      assert_equal "OK", body
    end
  end

  describe "in non-development environments" do
    it "allows requests based on the permitted hosts specified" do
      allowed_host = "allowed.org"
      mock_app do
        set :host_authorization, { permitted_hosts: [allowed_host] }

        get("/") { "OK" }
      end

      headers = { "HTTP_HOST" => allowed_host }
      request = Rack::MockRequest.new(@app)
      response = request.get("/", headers)

      assert_equal 200, response.status
      assert_equal "OK", response.body
    end

    it "stops requests based on the permitted hosts specified" do
      allowed_host = "allowed.org"
      mock_app do
        set :host_authorization, { permitted_hosts: [allowed_host] }

        get("/") { "OK" }
      end

      headers = { "HTTP_HOST" => "bad-host.org" }
      request = Rack::MockRequest.new(@app)
      response = request.get("/", headers)

      assert_equal 403, response.status
      assert_equal "Host not permitted", response.body
    end

    it "defaults to permit any hosts" do
      mock_app do
        get("/") { "OK" }
      end

      headers = { "HTTP_HOST" => "some-host.org" }
      request = Rack::MockRequest.new(@app)
      response = request.get("/", headers)

      assert_equal 200, response.status
      assert_equal "OK", response.body
    end

    it "stops the request using the configured response" do
      allowed_host = "allowed.org"
      status = 418
      message = "No coffee for you"
      mock_app do
        set :host_authorization, {
          permitted_hosts: [allowed_host],
          status: status,
          message: message,
        }

        get("/") { "OK" }
      end

      headers = { "HTTP_HOST" => "bad-host.org" }
      request = Rack::MockRequest.new(@app)
      response = request.get("/", headers)

      assert_equal status, response.status
      assert_equal message, response.body
    end

    it "restricts to the hosts given to permit_hosts" do
      mock_app do
        permit_hosts "allowed.org"
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "allowed.org" }
      assert_equal 200, response.status

      get "/", {}, { "HTTP_HOST" => "bad-host.org" }
      assert_equal 403, response.status
      assert_equal "Host not permitted", body # no development hint
    end

    it "keeps an explicit allowlist when protection is disabled" do
      mock_app do
        disable :protection
        set :host_authorization, { permitted_hosts: ["allowed.org"] }
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "bad-host.org" }
      assert_equal 403, response.status
    end

    it "keeps an allowlist set on Sinatra::Base when a subclass disables protection" do
      Sinatra::Base.set :host_authorization, { permitted_hosts: ["allowed.org"] }
      mock_app do
        disable :protection
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "bad-host.org" }
      assert_equal 403, response.status
    ensure
      Sinatra::Base.set :host_authorization, -> { default_host_authorization }
    end

    it "refuses a host_authorization value it does not understand" do
      mock_app do
        set :host_authorization, ["allowed.org"] # meant permitted_hosts: [...]
        get("/") { "OK" }
      end

      error = assert_raises(ArgumentError) { get "/" }
      assert_includes error.message, '["allowed.org"]'
    end

    it "permits any host with enable :host_authorization, as by default" do
      mock_app do
        enable :host_authorization
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "some-host.org" }
      assert_equal 200, response.status
    end

    it "accepts a Proc as the message" do
      mock_app do
        set :host_authorization, {
          permitted_hosts: ["allowed.org"],
          message: ->(host) { "Go away, #{host}" }
        }
        get("/") { "OK" }
      end

      get "/", {}, { "HTTP_HOST" => "bad-host.org" }
      assert_equal 403, response.status
      assert_equal "Go away, bad-host.org", body
    end

    it "allows custom logic with 'allow_if'" do
      allowed_host = "allowed.org"
      mock_app do
        set :host_authorization, {
          permitted_hosts: [allowed_host],
          allow_if: ->(env) do
            request = Sinatra::Request.new(env)
            request.path == "/allowed"
          end
        }

        get("/") { "OK" }
        get("/allowed") { "OK" }
      end

      headers = { "HTTP_HOST" => "some-host.org" }
      request = Rack::MockRequest.new(@app)
      response = request.get("/allowed", headers)
      assert_equal 200, response.status
      assert_equal "OK", response.body

      request = Rack::MockRequest.new(@app)
      response = request.get("/", headers)
      assert_equal 403, response.status
    end
  end
end
