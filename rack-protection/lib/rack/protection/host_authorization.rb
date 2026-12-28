# frozen_string_literal: true

require 'rack/protection'
require 'ipaddr'

module Rack
  module Protection
    ##
    # Prevented attack::   DNS rebinding and other Host header attacks
    # Supported browsers:: all
    # More info::          * https://en.wikipedia.org/wiki/DNS_rebinding
    #                      * https://portswigger.net/web-security/host-header
    #
    # Blocks HTTP requests with an unrecognized hostname in any of the following
    # HTTP headers: Host, X-Forwarded-Host, Forwarded, based on
    # {<tt>Request#forwarded_authority</tt>}[https://rubydoc.info/github/rack/rack/Rack/Request/Helpers#forwarded_authority-instance_method] and
    # {<tt>Request#host_authority</tt>}[https://rubydoc.info/github/rack/rack/Rack%2FRequest%2FHelpers:host_authority].
    #
    # == Options
    #
    # [<tt>:permitted_hosts</tt>] an Array of hosts to allow.  Elements can be as follows:
    #                             [<tt>String</tt> not starting with a dot] a hostname that must be a case-insensitive
    #                                                                       match to allow the request.
    #                             [<tt>String</tt> starting with a dot] allow matches from the entire domain, including
    #                                                                   any subdomain.
    #                             [<tt>IPAddr</tt>] Specific IP or IP Range to allow (based on <tt>#include?</tt>).
    #                                               Note that no DNS lookup is done - this is just based on the 
    #                                               value of the HTTP header.
    #
    # [<tt>:allow_if</tt>] a Proc that, if it returns true, allows the request regardless of the
    #                      value of <tt>:permitted_hosts</tt>. Default value is <tt>nil</tt>, meaning
    #                      <tt>:permitted_hosts</tt> is respected and there are no exceptions.
    # [<tt>:message</tt>] the response body for a blocked request. Can also be a Proc, which gets called
    #                     with the blocked hostname (or <tt>nil</tt>) and must return a String.
    # [Rack::Protection::Base options] options supported by Rack::Protection::Base may affect this middleware.
    #
    #
    # == Example: Allow specific hosts
    #
    #     use Rack::Protection::HostAuthorization, permitted_hosts: ["www.example.org", "sinatra.run"]
    #
    # == Example: Allow all subdomains
    #
    #     use Rack::Protection::HostAuthorization, permitted_hosts: [".example.org", ".sinatra.run"]
    #
    # == Example: Allow an IP range
    #
    #     use Rack::Protection::HostAuthorization, permitted_hosts: [ IPAddr.new("192.168.2.0/16") ]
    #
    # The `:allow_if` option can also be set to a proc to use custom allow/deny logic.
    class HostAuthorization < Base
      DOT = '.'
      PORT_REGEXP = /:\d+\z/.freeze
      SUBDOMAINS = /[a-z0-9\-.]+/.freeze
      private_constant :DOT,
                       :PORT_REGEXP,
                       :SUBDOMAINS
      default_options allow_if: nil,
                      message: 'Host not permitted'

      def initialize(*)
        super
        @permitted_hosts = []
        @domain_hosts = []
        @ip_hosts = []
        @all_permitted_hosts = Array(options[:permitted_hosts])

        @all_permitted_hosts.each do |host|
          case host
          when String
            if host.start_with?(DOT)
              domain = host[1..-1]
              @permitted_hosts << domain.downcase
              @domain_hosts << /\A#{SUBDOMAINS}\.#{Regexp.escape(domain)}\z/i
            else
              @permitted_hosts << host.downcase
            end
          when IPAddr then @ip_hosts << host
          end
        end
      end

      def accepts?(env)
        return true if options[:allow_if]&.call(env)
        return true if @all_permitted_hosts.empty?

        request = Request.new(env)
        origin_host = extract_host(request.host_authority)
        forwarded_host = extract_host(request.forwarded_authority)

        debug env, "#{self.class} " \
                   "@all_permitted_hosts=#{@all_permitted_hosts.inspect} " \
                   "@permitted_hosts=#{@permitted_hosts.inspect} " \
                   "@domain_hosts=#{@domain_hosts.inspect} " \
                   "@ip_hosts=#{@ip_hosts.inspect} " \
                   "origin_host=#{origin_host.inspect} " \
                   "forwarded_host=#{forwarded_host.inspect}"

        if host_permitted?(origin_host)
          if forwarded_host.nil?
            true
          else
            host_permitted?(forwarded_host)
          end
        else
          false
        end
      end

      def deny(env)
        host = blocked_host(env)
        warn env, "attack prevented by #{self.class}: host #{host.inspect} is not permitted"

        message = options[:message]
        message = message.call(host) if message.respond_to?(:call)
        [options[:status], { 'content-type' => 'text/plain' }, [message.to_s]]
      end
      # Has to come after `deny` - `default_reaction` is an `alias_method`, and would grab `Base#deny`
      default_reaction :deny

      private

      def blocked_host(env)
        request = Request.new(env)
        origin_host = extract_host(request.host_authority)
        return origin_host unless host_permitted?(origin_host)

        extract_host(request.forwarded_authority)
      end

      def extract_host(authority)
        authority.to_s.split(PORT_REGEXP).first&.downcase
      end

      def host_permitted?(host)
        exact_match?(host) || domain_match?(host) || ip_match?(host)
      end

      def exact_match?(host)
        @permitted_hosts.include?(host)
      end

      def domain_match?(host)
        return false if host.nil?
        return false if host.start_with?(DOT)

        @domain_hosts.any? { |domain_host| host.match?(domain_host) }
      end

      def ip_match?(host)
        @ip_hosts.any? { |ip_host| ip_host.include?(host) }
      rescue IPAddr::InvalidAddressError
        false
      end
    end
  end
end
