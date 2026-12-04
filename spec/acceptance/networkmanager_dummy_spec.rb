# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'networkmanager_connection dummy resource' do
  let(:connection_name) { 'puppet-dummy-test' }
  let(:interface_name)  { 'dummy-test0' }

  let(:dummy_manifest) do
    <<~PUPPET
      include networkmanager

      networkmanager_connection { '#{connection_name}':
        ensure         => present,
        type           => dummy,
        device         => '#{interface_name}',
        ipv4_method    => manual,
        ipv4_addresses => ['192.0.2.1/32'],
        ipv6_method    => disabled,
        require        => Class['networkmanager'],
      }
    PUPPET
  end

  let(:absent_manifest) do
    <<~PUPPET
      networkmanager_connection { '#{connection_name}':
        ensure => absent,
      }
    PUPPET
  end

  before do
    apply_manifest('include networkmanager', catch_failures: true)
    shell("nmcli connection delete '#{connection_name}'",
          acceptable_exit_codes: [0, 10])
  end

  after do
    shell("nmcli connection delete '#{connection_name}'",
          acceptable_exit_codes: [0, 10])
  end

  it 'creates a dummy connection idempotently' do
    apply_manifest(dummy_manifest, catch_failures: true)
    apply_manifest(dummy_manifest, catch_changes: true)

    type = shell(
      "nmcli -g connection.type connection show '#{connection_name}'",
    ).stdout.strip

    device = shell(
      "nmcli -g connection.interface-name connection show '#{connection_name}'",
    ).stdout.strip

    addresses = shell(
      "nmcli -g ipv4.addresses connection show '#{connection_name}'",
    ).stdout

    expect(type).to eq('dummy')
    expect(device).to eq(interface_name)
    expect(addresses).to include('192.0.2.1/32')
  end

  it 'deletes the dummy connection idempotently' do
    apply_manifest(dummy_manifest, catch_failures: true)
    apply_manifest(absent_manifest, catch_failures: true)
    apply_manifest(absent_manifest, catch_changes: true)

    result = shell(
      "nmcli connection show '#{connection_name}'",
      acceptable_exit_codes: [10],
    )

    expect(result.exit_code).to eq(10)
  end

  it 'activates the dummy interface with the configured address' do
    apply_manifest(dummy_manifest, catch_failures: true)

    # Explicitly activate the profile we're testing.
    shell("nmcli connection up '#{connection_name}'")

    # Check the resulting Linux interface, not just the saved NM profile.
    address = shell(
      "ip -o -4 address show dev '#{interface_name}'",
    ).stdout

    expect(address).to include('192.0.2.1/32')

    state = shell(
      "nmcli -g GENERAL.STATE device show '#{interface_name}'",
    ).stdout.strip

    expect(state).to match(%r{\A100 \(connected\)})

    # Puppet should remain idempotent while the profile is active.
    apply_manifest(dummy_manifest, catch_changes: true)
  end
end
