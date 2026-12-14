# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'networkmanager_connection resource properties' do
  let(:connection_name) { 'puppet-properties-test' }
  let(:interface) { 'br-props-test' }

  let(:initial_manifest) do
    <<~PUPPET
      networkmanager_connection { '#{connection_name}':
        ensure               => present,
        type                 => bridge,
        device               => '#{interface}',
        ipv4_method          => disabled,
        ipv6_method          => disabled,
        autoconnect          => false,
        autoconnect_priority => -100,
        ipv4_never_default   => true,
        ipv6_never_default   => true,
      }
    PUPPET
  end

  let(:update_manifest) do
    <<~PUPPET
      networkmanager_connection { '#{connection_name}':
        ensure               => present,
        type                 => bridge,
        device               => '#{interface}',
        ipv4_method          => disabled,
        ipv6_method          => disabled,
        autoconnect          => true,
        autoconnect_priority => 100,
        ipv4_never_default   => false,
        ipv6_never_default   => false,
      }
    PUPPET
  end

  let(:unmanaged_properties_manifest) do
    <<~PUPPET
      networkmanager_connection { '#{connection_name}':
        ensure               => present,
        type                 => bridge,
        device               => '#{interface}',
        ipv4_method          => disabled,
        ipv6_method          => disabled,
      }
    PUPPET
  end

  before do
    apply_manifest('include networkmanager', catch_failures: true)
    shell("nmcli connection delete '#{connection_name}'", acceptable_exit_codes: [0, 10])
  end

  after do
    shell("nmcli connection delete '#{connection_name}'", acceptable_exit_codes: [0, 10])
  end

  def connection_properties(name)
    shell(
      "nmcli -g connection.autoconnect,connection.autoconnect-priority,ipv4.never-default,ipv6.never-default connection show '#{name}'",
    ).stdout.lines.map(&:strip)
  end

  it 'creates the profile with the specified properties' do
    apply_manifest(initial_manifest, catch_failures: true)
    apply_manifest(initial_manifest, catch_changes: true)

    expect(connection_properties(connection_name)).to eq(
      %w[no -100 yes yes],
    )
  end

  it 'updates the properties' do
    apply_manifest(initial_manifest, catch_failures: true)
    apply_manifest(update_manifest, catch_failures: true)
    apply_manifest(update_manifest, catch_changes: true)

    expect(connection_properties(connection_name)).to eq(
      %w[yes 100 no no],
    )
  end

  it 'leaves unspecified properties unchanged' do
    apply_manifest(initial_manifest, catch_failures: true)
    apply_manifest(unmanaged_properties_manifest, catch_changes: true)

    expect(connection_properties(connection_name)).to eq(
      %w[no -100 yes yes],
    )
  end
end
