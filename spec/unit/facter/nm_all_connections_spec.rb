# frozen_string_literal: true

require 'spec_helper'
require 'facter'
require 'facter/nm_all_connections'

describe :nm_all_connections, type: :fact do
  subject(:fact) { Facter.fact(:nm_all_connections) }

  before do
    Facter.clear
    Facter.add(:kernel) { setcode { 'Linux' } }
    allow(Facter).to receive(:value).and_call_original
    allow(Facter::Core::Execution).to receive(:which).with('nmcli').and_return('/usr/bin/nmcli')
    allow(Facter::Core::Execution).to receive(:execute).and_return('')
  end

  it 'returns parsed network connections' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return("123:foo:ethernet:yes:0:no:/dbus/1:yes:eth0:activated:/active/1:/etc/foo.nmconnection\n")

    expect(fact.value).to eq(
      {
        'foo' => {
          'uuid' => '123',
          'type' => 'ethernet',
          'autoconnect' => true,
          'autoconnect_priority' => '0',
          'readonly' => false,
          'dbus_path' => '/dbus/1',
          'active' => true,
          'device' => 'eth0',
          'state' => 'activated',
          'active_path' => '/active/1',
          'filename' => '/etc/foo.nmconnection',
        },
      },
    )
  end

  it 'decodes an escaped colon in the final filename field' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return(<<~'OUTPUT')
        123:foo:ethernet:yes:0:no:/dbus/1:yes:eth0:activated:/active/1:/etc/foo\:profile.nmconnection
      OUTPUT

    expect(fact.value['foo']['filename']).to eq('/etc/foo:profile.nmconnection')
  end

  it 'decodes profile names without shifting subsequent columns' do
    # These are literal nmcli output rows, including its escape characters.
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return(<<~'OUTPUT')
        123:office\:wired:ethernet:yes:0:no:/dbus/1:yes:eth0:activated:/active/1:/etc/colon.nmconnection
        456:office\\wired:ethernet:no:0:no:/dbus/2:no::::
      OUTPUT

    expect(PuppetX::Voxpupuli::Networkmanager::Facts::AllConnections).to receive(:fetch_connection_details).with('office:wired')
    expect(PuppetX::Voxpupuli::Networkmanager::Facts::AllConnections).to receive(:fetch_connection_details).with('office\\wired')

    connections = fact.value
    expect(connections.keys).to eq(['office:wired', 'office\\wired'])
    expect(connections['office:wired']).to include('uuid' => '123', 'type' => 'ethernet', 'filename' => '/etc/colon.nmconnection')
    expect(connections['office\\wired']).to include('uuid' => '456', 'type' => 'ethernet', 'autoconnect' => false, 'active' => false)
    expect(connections['office\\wired']).not_to have_key('filename')
  end

  it 'preserves spaces in the first profile name when Facter strips command output' do
    # Facter strips leading and trailing whitespace from stdout.
    output = "123: office :ethernet:no:0:no:/dbus/1:no::::\n"
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return(output.strip)

    expect(PuppetX::Voxpupuli::Networkmanager::Facts::AllConnections).to receive(:fetch_connection_details).with(' office ')

    connections = fact.value
    expect(connections.keys).to eq([' office '])
    expect(connections[' office ']).to include('uuid' => '123', 'type' => 'ethernet')
  end

  it 'skips blank lines in nmcli output' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return("\n123:foo:ethernet:yes:0:no:/dbus/1:yes:eth0:activated:/active/1:/etc/foo.nmconnection\n\n")

    expect(fact.value.keys).to eq(['foo'])
  end

  it 'returns an empty hash when nmcli returns no connections' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return('')

    expect(fact.value).to eq({})
  end

  it 'returns an empty hash when nmcli fails' do
    allow(Facter::Core::Execution).to receive(:execute)
      .and_raise(Puppet::ExecutionFailure, 'nmcli failed')

    expect(fact.value).to be_nil
  end

  it 'does not add fact helpers to Object' do
    expect(Object.private_method_defined?(:fetch_connection_details)).to be(false)
    expect(Object.private_method_defined?(:split_profile_list)).to be(false)
  end

  it 'loads helpers from the PuppetX namespace' do
    expect(PuppetX::Voxpupuli::Networkmanager::Facts::AllConnections).to respond_to(:fetch_connection_details)
    expect(PuppetX::Voxpupuli::Networkmanager::Facts::AllConnections).to respond_to(:split_profile_list)
  end

  it 'parses provider-settable profile fields' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -f uuid,name,type,autoconnect,autoconnect-priority,readonly,dbus-path,active,device,state,active-path,filename con show')
      .and_return("123:foo:ethernet:yes:0:no:/dbus/1:yes:eth0:activated:/active/1:/etc/foo.nmconnection\n")

    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t connection show foo')
      .and_return(<<~OUTPUT)
        ipv4.method:auto
        ipv4.addresses:192.168.1.10/24
        ipv4.dns:8.8.8.8,1.1.1.1
        ipv4.gateway:192.168.1.1
        ipv6.method:ignore
        ipv6.addresses:2001:db8::1/64
        ipv6.dns:2001:4860:4860::8888,2001:4860:4860::8844
        ipv6.gateway:fe80::1
      OUTPUT

    expect(fact.value['foo']).to include(
      'ipv4' => {
        'method' => 'auto',
        'address' => ['192.168.1.10/24'],
        'dns' => ['8.8.8.8', '1.1.1.1'],
        'gateway' => '192.168.1.1',
      },
      'ipv6' => {
        'method' => 'ignore',
        'address' => ['2001:db8::1/64'],
        'dns' => ['2001:4860:4860::8888', '2001:4860:4860::8844'],
        'gateway' => 'fe80::1',
      },
    )
  end
end
