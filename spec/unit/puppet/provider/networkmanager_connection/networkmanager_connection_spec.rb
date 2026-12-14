# frozen_string_literal: true

require 'spec_helper'

Puppet::Provider.const_set(:NetworkmanagerConnection, Module.new) unless Puppet::Provider.const_defined?(:NetworkmanagerConnection, false)
require 'puppet/provider/networkmanager_connection/networkmanager_connection'

RSpec.describe Puppet::Provider::NetworkmanagerConnection::NetworkmanagerConnection do
  subject(:provider) { described_class.new }

  let(:context) { instance_double('Puppet::ResourceApi::BaseContext', 'context') }

  before do
    allow(context).to receive(:debug)
    allow(context).to receive(:err)
    allow(context).to receive(:notice)
  end

  describe '#get' do
    let(:nmcli_defaults) do
      <<~OUTPUT
        connection.autoconnect:yes
        connection.autoconnect-priority:0
        ipv4.never-default:no
        ipv6.never-default:no
      OUTPUT
    end

    it 'returns all connections when no filter is provided' do
      allow(provider).to receive(:list_connections).and_return(%w[foo bar])
      allow(provider).to receive(:fetch_connection_data).with(context, 'foo').and_return(
        {
          name: 'foo',
          ensure: 'present',
        },
      )
      allow(provider).to receive(:fetch_connection_data).with(context, 'bar').and_return(
        {
          name: 'bar',
          ensure: 'present',
        },
      )

      expect(provider.get(context, nil)).to eq [
        {
          name: 'foo',
          ensure: 'present',
        },
        {
          name: 'bar',
          ensure: 'present',
        },
      ]
    end

    it 'normalizes and filters requested names' do
      allow(provider).to receive(:list_connections).and_return(['foo'])
      allow(provider).to receive(:fetch_connection_data).with(context, 'foo').and_return(
        {
          name: 'foo',
          ensure: 'present',
        },
      )

      expect(provider.get(context, ['foo', nil, ''])).to eq [
        {
          name: 'foo',
          ensure: 'present',
        },
      ]
    end

    it 'returns no resource without querying details when a requested connection is absent' do
      allow(provider).to receive(:list_connections).and_return(['existing'])
      expect(provider).not_to receive(:fetch_connection_data)
      expect(context).not_to receive(:err)

      expect(provider.get(context, 'missing')).to eq([])
    end

    it 'returns an empty array when listing connections fails' do
      allow(provider).to receive(:list_connections).and_raise(Puppet::ExecutionFailure, 'nmcli failed')
      expect(context).to receive(:err).with(%r{nmcli failed})

      expect(provider.get(context, nil)).to eq([])
    end

    it 'logs when fetching a single connection fails' do
      allow(provider).to receive(:list_connections).and_return(['foo'])
      allow(provider).to receive(:nmcli).with('-t', 'connection', 'show', 'foo').and_raise(Puppet::ExecutionFailure, 'connection missing')
      expect(context).to receive(:err).with(%r{Error fetching NetworkManager connection 'foo': connection missing})

      expect(provider.get(context, 'foo')).to eq([])
    end

    it 'normalizes general state values into the type enum' do
      allow(provider).to receive(:list_connections).and_return(['foo'])
      allow(provider).to receive(:nmcli)
        .with('-t', 'connection', 'show', 'foo')
        .and_return(<<~COMMAND_OUTPUT)
          #{nmcli_defaults.chomp}
          GENERAL.STATE:100 (connected)
          connection.type:wifi
          connection.uuid:123
        COMMAND_OUTPUT

      expect(provider.get(context, 'foo')).to eq([
                                                   {
                                                     ensure: 'present',
                                                     name: 'foo',
                                                     type: 'wifi',
                                                     device: nil,
                                                     autoconnect: true,
                                                     autoconnect_priority: 0,
                                                     ipv4_method: nil,
                                                     ipv4_addresses: nil,
                                                     ipv4_dns: nil,
                                                     ipv4_dns_search: nil,
                                                     ipv4_gateway: nil,
                                                     ipv4_routes: [],
                                                     ipv4_never_default: false,
                                                     ipv6_method: nil,
                                                     ipv6_addresses: nil,
                                                     ipv6_dns: nil,
                                                     ipv6_dns_search: nil,
                                                     ipv6_gateway: nil,
                                                     ipv6_routes: [],
                                                     ipv6_never_default: false,
                                                     general_state: 'connected',
                                                   },
                                                 ])
    end

    it 'reads addresses and dns from connection profile fields' do
      allow(provider).to receive(:list_connections).and_return(['foo'])
      allow(provider).to receive(:nmcli)
        .with('-t', 'connection', 'show', 'foo')
        .and_return(<<~COMMAND_OUTPUT)
          #{nmcli_defaults.chomp}
          ipv4.addresses:192.168.1.10/24,192.168.1.11/24
          ipv4.dns:1.1.1.1,8.8.8.8
        COMMAND_OUTPUT

      expect(provider.get(context, 'foo')).to contain_exactly(
        include(
          ipv4_addresses: ['192.168.1.10/24', '192.168.1.11/24'],
          ipv4_dns: ['1.1.1.1', '8.8.8.8'],
        ),
      )
    end

    it 'reads routes from connection profile fields' do
      allow(provider).to receive(:list_connections).and_return(['foo'])
      allow(provider).to receive(:nmcli)
        .with('-t', 'connection', 'show', 'foo')
        .and_return(<<~COMMAND_OUTPUT)
          #{nmcli_defaults.chomp}
          ipv4.routes:10.10.0.0/16 10.0.2.1 100 src=10.0.2.10,10.20.0.0/16 10.0.2.1 200
          ipv6.routes:2001:db8:10::/64 2001:db8::1 100 src=2001:db8::10
        COMMAND_OUTPUT

      expect(provider.get(context, 'foo')).to contain_exactly(
        include(
          ipv4_routes: [
            { 'destination' => '10.10.0.0/16', 'next_hop' => '10.0.2.1', 'metric' => 100, 'source' => '10.0.2.10' },
            { 'destination' => '10.20.0.0/16', 'next_hop' => '10.0.2.1', 'metric' => 200 },
          ],
          ipv6_routes: [
            { 'destination' => '2001:db8:10::/64', 'next_hop' => '2001:db8::1', 'metric' => 100, 'source' => '2001:db8::10' },
          ],
        ),
      )
    end

    it 'reads connection properties with the correct value types' do
      allow(provider).to receive(:list_connections).and_return(['foo'])
      allow(provider).to receive(:nmcli)
        .with('-t', 'connection', 'show', 'foo')
        .and_return(<<~OUTPUT)
          connection.autoconnect:no
          connection.autoconnect-priority:-100
          ipv4.never-default:yes
          ipv6.never-default:yes
        OUTPUT

      expect(provider.get(context, 'foo')).to contain_exactly(
        include(
          autoconnect: false,
          autoconnect_priority: -100,
          ipv4_never_default: true,
          ipv6_never_default: true,
        ),
      )
    end
  end

  describe '#list_connections' do
    it 'filters blank entries from nmcli output' do
      allow(provider).to receive(:nmcli).with('-t', '-f', 'name', 'connection', 'show').and_return("foo\n\nbar\n\n")

      expect(provider.send(:list_connections)).to eq(%w[foo bar])
    end

    it 'preserves spaces belonging to profile names' do
      allow(provider).to receive(:nmcli).with('-t', '-f', 'name', 'connection', 'show').and_return(" bar \n")

      expect(provider.send(:list_connections)).to eq([' bar '])
    end

    it 'decodes escaped colons and backslashes in profile names' do
      # A single-quoted heredoc preserves nmcli's escaping literally.
      allow(provider).to receive(:nmcli).with('-t', '-f', 'name', 'connection', 'show').and_return(<<~'OUTPUT')
        office\:wired
        office\\wired
      OUTPUT

      expect(provider.send(:list_connections)).to eq(['office:wired', 'office\\wired'])
    end
  end

  describe '#set' do
    it 'requires a type when creating a connection' do
      expect do
        provider.set(context, {
                       'home' => {
                         is: {},
                         should: {
                           name: 'home',
                           ensure: 'present',
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{requires 'type'})
    end

    it 'creates a connection with its settings in a single command even when reapply is requested' do
      expect(context).to receive(:notice).with("Creating 'home'")
      expect(provider).to receive(:nmcli).with(
        'connection', 'add', 'con-name', 'home', 'type', 'bridge',
        'connection.interface-name', 'br-home',
        'connection.autoconnect', 'true',
        'connection.autoconnect-priority', '-100',
        'ipv4.method', 'manual',
        'ipv4.addresses', '192.0.2.2/24',
        'ipv4.dns', '192.0.2.53,192.0.2.54',
        'ipv4.never-default', 'true',
        'ipv6.method', 'disabled'
      ).once

      provider.set(context, {
                     'home' => {
                       is: {},
                       should: {
                         name: 'home',
                         ensure: 'present',
                         type: 'bridge',
                         device: 'br-home',
                         reapply: true,
                         autoconnect: true,
                         autoconnect_priority: -100,
                         ipv4_method: 'manual',
                         ipv4_addresses: ['192.0.2.2/24'],
                         ipv4_dns: ['192.0.2.53', '192.0.2.54'],
                         ipv4_never_default: true,
                         ipv6_method: 'disabled',
                       },
                     },
                   })
    end

    it 'disables autoconnect in the initial creation command when requested' do
      expect(context).to receive(:notice).with("Creating 'home'")
      expect(provider).to receive(:nmcli).with('connection', 'add', 'con-name', 'home', 'type', 'bridge', 'connection.autoconnect', 'false')

      provider.set(context, {
                     'home' => {
                       is: {},
                       should: { name: 'home', ensure: 'present', type: 'bridge', autoconnect: false },
                     },
                   })
    end

    it 'validates routes before creating a connection' do
      expect(context).to receive(:notice).with("Creating 'home'")
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'home' => {
                         is: {},
                         should: {
                           name: 'home', ensure: 'present', type: 'bridge',
                           ipv4_addresses: ['192.0.2.2/24'],
                           ipv4_routes: [{ destination: '192.0.2.0/24' }],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{connected network '192.0.2.0/24'})
    end

    it 'creates a connection when Puppet represents absent as a symbol' do
      expect(context).to receive(:notice).with("Creating 'home'")
      expect(provider).to receive(:nmcli).with('connection', 'add', 'con-name', 'home', 'type', 'wifi')

      provider.set(context, {
                     'home' => {
                       is: {
                         name: 'home',
                         ensure: :absent,
                       },
                       should: {
                         name: 'home',
                         ensure: :present,
                         type: 'wifi',
                       },
                     },
                   })
    end

    it 'updates a connection when resource exists' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).to receive(:nmcli).with(
        'connection', 'modify', 'office',
        'connection.autoconnect', 'false',
        'connection.autoconnect-priority', '-100',
        'ipv4.addresses', '10.0.0.10/24,10.0.0.11/24',
        'ipv4.dns', '1.1.1.1,8.8.8.8',
        'ipv4.never-default', 'true',
        'ipv6.never-default', 'true'
      )

      provider.set(context, {
                     'office' => {
                       is: {
                         name: 'office',
                         ensure: 'present',
                       },
                       should: {
                         name: 'office',
                         ensure: 'present',
                         ipv4_addresses: ['10.0.0.10/24', '10.0.0.11/24'],
                         ipv4_dns: ['1.1.1.1', '8.8.8.8'],
                         ipv4_never_default: true,
                         ipv6_never_default: true,
                         autoconnect: false,
                         autoconnect_priority: -100,
                       },
                     },
                   })
    end

    it 'updates a connection when routes are provided' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).to receive(:nmcli).with('connection', 'modify', 'office',
                                               'ipv4.routes', '10.10.0.0/16 10.0.2.1 100 src=10.0.2.10',
                                               'ipv6.routes', '2001:db8:10::/64 2001:db8::1 100 src=2001:db8::10')

      provider.set(context, {
                     'office' => {
                       is: {
                         name: 'office',
                         ensure: 'present',
                       },
                       should: {
                         name: 'office',
                         ensure: 'present',
                         ipv4_routes: [
                           { destination: '10.10.0.0/16', next_hop: '10.0.2.1', metric: 100, source: '10.0.2.10' },
                         ],
                         ipv6_routes: [
                           { destination: '2001:db8:10::/64', next_hop: '2001:db8::1', metric: 100, source: '2001:db8::10' },
                         ],
                       },
                     },
                   })
    end

    it 'adds an address and uses it as the preferred source for the default route' do
      expect(context).to receive(:notice).with("Updating 'lan0'")
      expect(provider).to receive(:nmcli).with('connection', 'modify', 'lan0',
                                               'ipv4.method', 'manual',
                                               'ipv4.addresses', '192.168.1.10/24,192.0.2.10/24',
                                               'ipv4.routes', '0.0.0.0/0 192.168.1.1 src=192.168.1.10')

      provider.set(context, {
                     'lan0' => {
                       is: {
                         name: 'lan0',
                         ensure: 'present',
                       },
                       should: {
                         name: 'lan0',
                         ensure: 'present',
                         ipv4_method: 'manual',
                         ipv4_addresses: ['192.168.1.10/24', '192.0.2.10/24'],
                         ipv4_routes: [
                           {
                             destination: '0.0.0.0/0',
                             next_hop: '192.168.1.1',
                             source: '192.168.1.10',
                           },
                         ],
                       },
                     },
                   })
    end

    it 'rejects a route source from the wrong address family' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'office' => {
                         is: {
                           name: 'office',
                           ensure: 'present',
                         },
                         should: {
                           name: 'office',
                           ensure: 'present',
                           ipv6_routes: [
                             { destination: '2001:db8:10::/64', source: '192.0.2.10' },
                           ],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{invalid ipv6 route source '192.0.2.10'})
    end

    it 'rejects an IPv4 connected network in the static routes' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'office' => {
                         is: {
                           name: 'office',
                           ensure: 'present',
                         },
                         should: {
                           name: 'office',
                           ensure: 'present',
                           ipv4_addresses: ['10.0.2.15/24'],
                           ipv4_routes: [
                             { destination: '10.0.2.0/24', next_hop: '0.0.0.0', metric: 100 },
                           ],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{connected network '10.0.2.0/24'})
    end

    it 'rejects an IPv4 default route when an IPv4 gateway is set' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'office' => {
                         is: {
                           name: 'office',
                           ensure: 'present',
                         },
                         should: {
                           name: 'office',
                           ensure: 'present',
                           ipv4_gateway: '10.0.2.2',
                           ipv4_routes: [
                             { destination: '0.0.0.0/0', next_hop: '10.0.2.2', metric: 100 },
                           ],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{both ipv4_gateway and a default route})
    end

    it 'reports an invalid address as a Puppet error' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'office' => {
                         is: {
                           name: 'office',
                           ensure: 'present',
                         },
                         should: {
                           name: 'office',
                           ensure: 'present',
                           ipv4_addresses: ['invalid-address'],
                           ipv4_routes: [
                             { destination: '10.0.0.0/24' },
                           ],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{Connection 'office' has invalid ipv4 address 'invalid-address'})
    end

    it 'reports a missing route destination as a Puppet error' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'office' => {
                         is: {
                           name: 'office',
                           ensure: 'present',
                         },
                         should: {
                           name: 'office',
                           ensure: 'present',
                           ipv4_gateway: '10.0.0.1',
                           ipv4_routes: [
                             { metric: 100 },
                           ],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{Connection 'office' has invalid ipv4 route destination})
    end

    it 'rejects IPv6 connected and gateway routes using the same rules' do
      expect(context).to receive(:notice).twice
      expect(provider).not_to receive(:nmcli)

      expect do
        provider.set(context, {
                       'connected' => {
                         is: { name: 'connected', ensure: 'present' },
                         should: {
                           name: 'connected',
                           ensure: 'present',
                           ipv6_addresses: ['2001:db8::10/64'],
                           ipv6_routes: [{ destination: '2001:db8::/64' }],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{connected network '2001:db8::/64'})

      expect do
        provider.set(context, {
                       'default' => {
                         is: { name: 'default', ensure: 'present' },
                         should: {
                           name: 'default',
                           ensure: 'present',
                           ipv6_gateway: '2001:db8::1',
                           ipv6_routes: [{ destination: '::/0', next_hop: '2001:db8::1' }],
                         },
                       },
                     })
      end.to raise_error(Puppet::Error, %r{both ipv6_gateway and a default route})
    end

    it 'reapplies the device immediately when requested' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).to receive(:nmcli).with('connection', 'modify', 'office',
                                               'connection.interface-name', 'enp0s8',
                                               'ipv4.method', 'auto')
      expect(provider).to receive(:nmcli).with('device', 'reapply', 'enp0s8')

      provider.set(context, {
                     'office' => {
                       is: {
                         name: 'office',
                         ensure: 'present',
                       },
                       should: {
                         name: 'office',
                         ensure: 'present',
                         device: 'enp0s8',
                         ipv4_method: 'auto',
                         reapply: true,
                       },
                     },
                   })
    end

    it 'resolves the interface name for reapply when device is omitted' do
      expect(context).to receive(:notice).with("Updating 'office'")
      expect(provider).to receive(:nmcli).with('connection', 'modify', 'office',
                                               'ipv4.method', 'auto')
      expect(provider).to receive(:nmcli).with('-t', '-f', 'connection.interface-name', 'connection', 'show', 'office').and_return('connection.interface-name:enp0s8')
      expect(provider).to receive(:nmcli).with('device', 'reapply', 'enp0s8')

      provider.set(context, {
                     'office' => {
                       is: {
                         name: 'office',
                         ensure: 'present',
                       },
                       should: {
                         name: 'office',
                         ensure: 'present',
                         ipv4_method: 'auto',
                         reapply: true,
                       },
                     },
                   })
    end

    it 'deletes a connection when ensure is absent' do
      expect(context).to receive(:notice).with("Deleting 'old'")
      expect(provider).to receive(:nmcli).with('connection', 'delete', 'old')

      provider.set(context, {
                     'old' => {
                       is: {
                         name: 'old',
                         ensure: 'present',
                       },
                       should: {
                         name: 'old',
                         ensure: 'absent',
                       },
                     },
                   })
    end

    it 'deletes a connection when Puppet represents absent as a symbol' do
      expect(context).to receive(:notice).with("Deleting 'old'")
      expect(provider).to receive(:nmcli).with('connection', 'delete', 'old')

      provider.set(context, {
                     'old' => {
                       is: {
                         name: 'old',
                         ensure: :present,
                       },
                       should: {
                         name: 'old',
                         ensure: :absent,
                       },
                     },
                   })
    end
  end

  describe '#parse_boolean' do
    it 'rejects unexpected Boolean values' do
      expect do
        provider.send(:parse_boolean, { 'foo' => 'invalid' }, 'foo')
      end.to raise_error(Puppet::Error, %r{Unexpected value})
    end
  end

  describe '#parse_integer' do
    it 'rejects invalid integers' do
      expect do
        provider.send(:parse_integer, { 'foo' => 'invalid' }, 'foo')
      end.to raise_error(Puppet::Error, %r{Unexpected value})
    end
  end
end
