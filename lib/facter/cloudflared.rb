# frozen_string_literal: true

# cloudflared: { 'installed' => '2026.11.1', 'latest' => '2026.12.0' }
# 'latest' is the newest GitHub release; it is left out if GitHub cannot be reached.
Facter.add(:cloudflared) do
  confine { File.executable?('/usr/bin/cloudflared') }

  setcode do
    require 'net/http'

    result = {}
    output = Facter::Core::Execution.execute('/usr/bin/cloudflared --version', on_fail: nil)
    installed = output.to_s[%r{version (\S+)}, 1]
    result['installed'] = installed if installed

    begin
      # releases/latest redirects to .../releases/tag/<version>
      uri = URI('https://github.com/cloudflare/cloudflared/releases/latest')
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        http.head(uri.path)
      end
      latest = response['location'].to_s[%r{/releases/tag/([^/]+)\z}, 1]
      result['latest'] = latest if latest
    rescue StandardError => e
      Facter.debug("cloudflared fact: could not look up latest release: #{e.message}")
    end

    result
  end
end
