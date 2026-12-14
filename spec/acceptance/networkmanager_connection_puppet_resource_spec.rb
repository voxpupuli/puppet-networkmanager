# frozen_string_literal: true

require 'spec_helper_acceptance'
require 'shellwords'

describe 'networkmanager_connection puppet resource' do
  before do
    apply_manifest('include networkmanager', catch_failures: true)
  end

  it 'lists and inspects an existing connection' do
    result = shell('puppet resource networkmanager_connection')

    connection = result.stdout[%r{networkmanager_connection \{ '([^']+)':}, 1]
    expect(connection).not_to be_nil

    result = shell("puppet resource networkmanager_connection #{Shellwords.escape(connection)}")
    expect(result.stdout).to include("networkmanager_connection { '#{connection}':")
  end

  context 'with an Ethernet bond port' do
    let(:bond_name) { 'puppet-test-bond' }
    let(:port_name) { 'puppet-test-bond-port' }

    before do
      shell("nmcli connection add type bond con-name '#{bond_name}' " \
            'ifname pnm-test-bond bond.options mode=active-backup connection.autoconnect no')
      shell("nmcli connection add type ethernet slave-type bond con-name '#{port_name}' " \
            "ifname pnm-test-port master '#{bond_name}' connection.autoconnect no")
    end

    after do
      shell("nmcli connection delete id '#{port_name}'", acceptable_exit_codes: [0, 10])
      shell("nmcli connection delete id '#{bond_name}'", acceptable_exit_codes: [0, 10])
    end

    it 'lists the port even though it has no IP settings' do
      profile = shell("nmcli -t connection show '#{port_name}'").stdout
      expect(profile).not_to match(%r{^ipv[46]\.never-default:})

      resources = shell('puppet resource networkmanager_connection').stdout
      expect(resources).to include("networkmanager_connection { '#{port_name}':")
    end
  end
end
