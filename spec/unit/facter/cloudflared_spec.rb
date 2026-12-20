# frozen_string_literal: true

require 'spec_helper'

describe 'cloudflared fact' do
  let(:http) { instance_double(Net::HTTP) }

  before do
    Facter.clear
    allow(File).to receive(:executable?).and_call_original
    allow(File).to receive(:executable?).with('/usr/bin/cloudflared').and_return(true)
    allow(Facter::Core::Execution).to receive(:execute)
      .with('/usr/bin/cloudflared --version', on_fail: nil)
      .and_return('cloudflared version 2026.11.1 (built 2026-11-04-1200 UTC)')
    load File.expand_path('../../../lib/facter/cloudflared.rb', __dir__)
  end

  after { Facter.clear }

  it 'reports the installed and latest versions' do
    allow(Net::HTTP).to receive(:start).and_yield(http)
    allow(http).to receive(:head).with('/cloudflare/cloudflared/releases/latest')
                                 .and_return('location' => 'https://github.com/cloudflare/cloudflared/releases/tag/2026.12.2')

    expect(Facter.value(:cloudflared)).to eq('installed' => '2026.11.1', 'latest' => '2026.12.2')
  end

  it 'leaves out latest when GitHub is unreachable' do
    allow(Net::HTTP).to receive(:start).and_raise(SocketError, 'getaddrinfo failed')

    expect(Facter.value(:cloudflared)).to eq('installed' => '2026.11.1')
  end

  it 'is not set when cloudflared is not installed' do
    allow(File).to receive(:executable?).with('/usr/bin/cloudflared').and_return(false)

    expect(Facter.value(:cloudflared)).to be_nil
  end
end
