# frozen_string_literal: true

require 'rack/protection'

module Rack
  module Protection
    ##
    # Prevented attack::   Non-permanent XSS
    # Supported browsers:: Legacy browsers (Internet Explorer and old Chrome versions)
    # More infos::         https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/X-XSS-Protection
    #
    # Sets X-XSS-Protection to disable the legacy browser XSS filter by default.
    # The filter can introduce XSS vulnerabilities, so 0 matches current guidance.
    # Set xss_mode to :block or :sanitize only if you need legacy browser support.
    #
    # Options:
    # xss_mode:: How the browser should handle the legacy XSS filter (default: 0)
    class XSSHeader < Base
      default_options xss_mode: 0, nosniff: true

      def call(env)
        status, headers, body = @app.call(env)
        headers['x-xss-protection']       ||= xss_protection_header if html? headers
        headers['x-content-type-options'] ||= 'nosniff'             if options[:nosniff]
        [status, headers, body]
      end

      private
        def xss_protection_header
          options[:xss_mode].to_s == '0' ? '0' : "1; mode=#{options[:xss_mode]}"
        end
    end
  end
end
