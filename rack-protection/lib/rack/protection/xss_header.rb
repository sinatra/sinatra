# frozen_string_literal: true

require 'rack/protection'

module Rack
  module Protection
    ##
    # Prevented attack::   Non-permanent XSS
    # Supported browsers:: Internet Explorer 8+ and older versions of Chrome
    # More infos::         https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/X-XSS-Protection
    #
    # Sets X-XSS-Protection header to tell the browser to block attacks. The
    # header is deprecated and ignored by modern browsers, which recommend
    # using Content-Security-Policy instead.
    #
    # Options:
    # xss_mode:: How the browser should prevent the attack (default: :block).
    #            Set to 0 to send <tt>0</tt> and disable the browser's XSS
    #            filter. Set to nil to not send the header.
    class XSSHeader < Base
      default_options xss_mode: :block, nosniff: true

      def call(env)
        status, headers, body = @app.call(env)
        xss_protection = header_value
        headers['x-xss-protection']       ||= xss_protection if xss_protection && html?(headers)
        headers['x-content-type-options'] ||= 'nosniff'        if options[:nosniff]
        [status, headers, body]
      end

      private

      def header_value
        case options[:xss_mode]
        when 0, '0' then '0'
        when nil then nil
        else "1; mode=#{options[:xss_mode]}"
        end
      end
    end
  end
end
