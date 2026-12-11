# frozen_string_literal: true

require 'spec_helper_acceptance'
require 'securerandom'
require 'shellwords'

describe 'networkmanager_connection with escaped profile names' do
  ['puppet-name:colon', 'puppet-name\\backslash'].each do |connection_name|
    context "with profile name #{connection_name.inspect}" do
      context 'when the profile was created outside Puppet' do
        let(:profile_uuid) { SecureRandom.uuid }

        before do
          apply_manifest('include networkmanager', catch_failures: true)

          command = [
            'nmcli', 'connection', 'add', 'type', 'bridge',
            'con-name', connection_name, 'ifname', 'pnm-name-test',
            'connection.uuid', profile_uuid,
            'connection.autoconnect', 'no',
            'ipv4.method', 'disabled', 'ipv6.method', 'disabled',
          ]
          shell(Shellwords.join(command))
        end

        after do
          shell(Shellwords.join(['nmcli', 'connection', 'delete', 'uuid', profile_uuid]), acceptable_exit_codes: [0, 10])
        end

        it 'recognizes the existing inactive profile by its literal name' do
          result = shell(Shellwords.join(['puppet', 'resource', 'networkmanager_connection', connection_name]))

          expect(result.stdout).to match(%r{ensure\s*=>\s*'present'})
        end

        it 'reports the literal name and profile details in nm_all_connections' do
          result = shell('puppet facts show nm_all_connections --render-as json')
          connections = JSON.parse(result.stdout).fetch('nm_all_connections')

          expect(connections).to have_key(connection_name)
          expect(connections[connection_name]).to include(
            'uuid' => profile_uuid,
            'type' => 'bridge',
            'autoconnect' => false,
            'active' => false,
            # Details come from a second nmcli call that must use the decoded name.
            'ipv4' => include('method' => 'disabled'),
            'ipv6' => include('method' => 'disabled'),
          )
        end
      end

      context 'when Puppet manages the profile' do
        let(:present_manifest) do
          # Puppet keeps a backslash literal in a single-quoted string unless
          # it is followed by another backslash or a quote, so neither test
          # name needs escaping.
          <<~PUPPET
            include networkmanager

            networkmanager_connection { '#{connection_name}':
              ensure      => present,
              type        => bridge,
              device      => 'pnm-name-test',
              ipv4_method => disabled,
              ipv6_method => disabled,
              reapply     => false,
              require     => Class['networkmanager'],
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

        # UUIDs of every profile with this exact name. More than one means
        # Puppet failed to recognise its own profile and created another.
        def profile_uuids(name)
          command = ['nmcli', '-g', 'connection.uuid', 'connection', 'show', 'id', name]
          shell(Shellwords.join(command), acceptable_exit_codes: [0, 10]).stdout.lines.map(&:strip).reject(&:empty?)
        end

        # Deleting by id removes every profile with the name, including duplicates.
        def delete_profiles(name)
          shell(Shellwords.join(['nmcli', 'connection', 'delete', 'id', name]), acceptable_exit_codes: [0, 10])
        end

        before do
          apply_manifest('include networkmanager', catch_failures: true)
          delete_profiles(connection_name)
        end

        after do
          delete_profiles(connection_name)
        end

        it 'creates exactly one profile and is idempotent' do
          apply_manifest(present_manifest, catch_failures: true)
          apply_manifest(present_manifest, catch_changes: true)

          expect(profile_uuids(connection_name).size).to eq(1)
        end

        it 'removes the profile with ensure => absent' do
          apply_manifest(present_manifest, catch_failures: true)
          apply_manifest(absent_manifest, catch_failures: true)
          apply_manifest(absent_manifest, catch_changes: true)

          expect(profile_uuids(connection_name)).to be_empty
        end
      end
    end
  end
end
