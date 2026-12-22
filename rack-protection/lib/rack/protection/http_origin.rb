# frozen_string_literal: true

require 'rack/protection'

module Rack
  module Protection
    ##
    # Prevented attack::   CSRF
    # Supported browsers:: Google Chrome 4, Safari 3.1, Firefox 70, Edge 70 and later.
    #                      See https://caniuse.com/mdn-http_headers_origin, for a complete list.
    # More infos::         * http://en.wikipedia.org/wiki/Cross-site_request_forgery
    #                      * http://tools.ietf.org/html/draft-abarth-origin
    #                      * https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Origin
    #
    # Rejects any {unsafe request}[https://httpwg.org/specs/rfc9110.html#safe.methods]
    # whose Origin HTTP header does not match one of the origins given to <tt>:permitted_origins</tt>.
    # Note that if the Origin is the same as the request host, the request is always allowed.
    # If there is no Origin header for an unsafe request, it is allowed by default, since
    # many legitimate clients do not send one; pass <tt>:deny_missing_origin</tt> to reject
    # such requests instead.
    #
    # == Options
    #
    # [<tt>:permitted_origins</tt>] A String or Array of Strings representing the *additional* allowed origins for
    #                               an unsafe request. The values must be exact matches for the 
    #                               value provided in the Origin header.  Generally speaking, this means
    #                               that you should include the scheme, and include the port *only* if it 
    #                               is not the default port for the scheme (80 for http and 443 for https).
    #
    # [<tt>:allow_if</tt>] A Proc to be used for custom logic, superseding the values in <tt>:permitted_origins</tt>.
    #                      By default, this is <tt>nil</tt>, meaning that <tt>:permitted_origins</tt> control
    #                      the behavior. Note that if the Origin is the same as the request host,
    #                      this Proc is not evaluated and the request is allowed.
    #
    # [<tt>:deny_missing_origin</tt>] When <tt>true</tt>, unsafe requests without an Origin header
    #                      (or with an empty one) are rejected, unless <tt>:allow_if</tt> allows them.
    #                      Defaults to <tt>false</tt>.
    #
    # [Rack::Protection::Base options] options supported by Rack::Protection::Base may affect this middleware.
    #
    #
    # == Example: Including your local dev environment
    #
    #     use Rack::Protection, permitted_origins: ["http://localhost:3000", "http://127.0.0.1:3000"]
    #
    class HttpOrigin < Base
      DEFAULT_PORTS = { 'http' => 80, 'https' => 443, 'coffee' => 80 }
      default_reaction :deny
      default_options allow_if: nil, deny_missing_origin: false

      def base_url(env)
        request = Rack::Request.new(env)
        port = ":#{request.port}" unless request.port == DEFAULT_PORTS[request.scheme]
        "#{request.scheme}://#{request.host}#{port}"
      end

      def accepts?(env)
        return true if safe? env

        origin = env['HTTP_ORIGIN']
        if origin.nil? || origin.empty?
          return true unless options[:deny_missing_origin]

          return !!options[:allow_if]&.call(env)
        end
        return true if base_url(env) == origin
        return true if options[:allow_if]&.call(env)

        permitted_origins = options[:permitted_origins]
        Array(permitted_origins).include? origin
      end
    end
  end
end
