# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'networkmanager_connection_state resource' do
  let(:old_profile) { 'puppet-state-old' }
  let(:new_profile) { 'puppet-state-new' }
  let(:interface_name) { 'pnm-state0' }

  before do
    apply_manifest('include networkmanager', catch_failures: true)
    [old_profile, new_profile].each do |name|
      shell("nmcli connection delete id '#{name}'", acceptable_exit_codes: [0, 10])
    end
  end

  after do
    [old_profile, new_profile].each do |name|
      shell("nmcli connection delete id '#{name}'", acceptable_exit_codes: [0, 10])
    end
  end

  def active_profile_names
    shell('nmcli -t -f NAME connection show --active').stdout.lines.map(&:chomp)
  end

  it 'creates the profile before activating it and manages its state idempotently' do
    # Declare activation first to exercise its automatic dependency on the profile.
    active_manifest = <<~PUPPET
      networkmanager_connection_state { '#{old_profile}':
        state => active,
      }

      networkmanager_connection { '#{old_profile}':
        ensure             => present,
        type               => dummy,
        device             => '#{interface_name}',
        autoconnect        => false,
        ipv4_method        => manual,
        ipv4_addresses     => ['192.0.2.1/32'],
        ipv4_never_default => true,
        ipv6_method        => disabled,
        reapply            => false,
      }
    PUPPET

    inactive_manifest = <<~PUPPET
      networkmanager_connection_state { '#{old_profile}':
        state => inactive,
      }
    PUPPET

    apply_manifest(active_manifest, catch_failures: true)
    expect(active_profile_names).to include(old_profile)
    apply_manifest(active_manifest, catch_changes: true)

    apply_manifest(inactive_manifest, catch_failures: true)
    expect(active_profile_names).not_to include(old_profile)
    apply_manifest(inactive_manifest, catch_changes: true)
  end

  it 'leaves an inactive profile inactive when activation is requested in noop mode' do
    apply_manifest(<<~PUPPET, catch_failures: true)
      networkmanager_connection { '#{old_profile}':
        ensure             => present,
        type               => dummy,
        device             => '#{interface_name}',
        autoconnect        => false,
        ipv4_method        => manual,
        ipv4_addresses     => ['192.0.2.1/32'],
        ipv4_never_default => true,
        ipv6_method        => disabled,
        reapply            => false,
      }
    PUPPET
    expect(active_profile_names).not_to include(old_profile)

    active_manifest = <<~PUPPET
      networkmanager_connection_state { '#{old_profile}':
        state => active,
      }
    PUPPET

    apply_manifest(active_manifest, noop: true, catch_failures: true)
    expect(active_profile_names).not_to include(old_profile)
  end

  it 'recognizes that activating another profile on the same device deactivates the old one' do
    profiles_manifest = <<~PUPPET
      networkmanager_connection { ['#{old_profile}', '#{new_profile}']:
        ensure             => present,
        type               => dummy,
        device             => '#{interface_name}',
        autoconnect        => false,
        ipv4_method        => manual,
        ipv4_addresses     => ['192.0.2.1/32'],
        ipv4_never_default => true,
        ipv6_method        => disabled,
        reapply            => false,
      }
    PUPPET

    apply_manifest(profiles_manifest, catch_failures: true)
    shell("nmcli connection up id '#{old_profile}'")
    expect(active_profile_names).to include(old_profile)

    # Activating the new profile deactivates the old one before Puppet evaluates
    # its state resource. A cached 'active' state would cause a redundant down.
    switch_manifest = <<~PUPPET
      networkmanager_connection_state { '#{new_profile}':
        state => active,
      }
      -> networkmanager_connection_state { '#{old_profile}':
        state => inactive,
      }
    PUPPET

    apply_manifest(switch_manifest, catch_failures: true)
    expect(active_profile_names).to include(new_profile)
    expect(active_profile_names).not_to include(old_profile)
    apply_manifest(switch_manifest, catch_changes: true)
  end
end
