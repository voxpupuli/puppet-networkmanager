# frozen_string_literal: true

require 'spec_helper'
require 'facter'
require 'facter/nm_all_devices'

describe :nm_all_devices, type: :fact do
  subject(:fact) { Facter.fact(:nm_all_devices) }

  before do
    Facter.clear
    Facter.add(:kernel) { setcode { 'Linux' } }
    allow(Facter).to receive(:value).and_call_original
    allow(Facter::Core::Execution).to receive(:which).with('nmcli').and_return('/usr/bin/nmcli')
    allow(Facter::Core::Execution).to receive(:execute).and_return('')
  end

  it 'returns parsed network devices' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -e yes -c no -f device,type,state,ip4-connectivity,ip6-connectivity,dbus-path,connection,con-uuid,con-path device')
      .and_return("eth0:ethernet:connected:full:full:/dbus/dev0:System eth0:uuid-1:/dbus/con0\n")

    expect(fact.value).to eq(
      {
        'eth0' => {
          'type' => 'ethernet',
          'state' => 'connected',
          'ip4_connectivity' => 'full',
          'ip6_connectivity' => 'full',
          'dbus_path' => '/dbus/dev0',
          'connection' => 'System eth0',
          'con_uuid' => 'uuid-1',
          'con_path' => '/dbus/con0',
        },
      },
    )
  end

  it 'decodes connection names without shifting subsequent columns' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -e yes -c no -f device,type,state,ip4-connectivity,ip6-connectivity,dbus-path,connection,con-uuid,con-path device')
      .and_return(<<~'OUTPUT')
        eth0:ethernet:connected:full:full:/dbus/dev0:office\:wired:uuid-1:/dbus/con0
        eth1:ethernet:connected:full:full:/dbus/dev1:office\\wired:uuid-2:/dbus/con1
      OUTPUT

    devices = fact.value
    expect(devices['eth0']).to include('connection' => 'office:wired', 'con_uuid' => 'uuid-1', 'con_path' => '/dbus/con0')
    expect(devices['eth1']).to include('connection' => 'office\\wired', 'con_uuid' => 'uuid-2', 'con_path' => '/dbus/con1')
  end

  it 'preserves spaces in connection names' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -e yes -c no -f device,type,state,ip4-connectivity,ip6-connectivity,dbus-path,connection,con-uuid,con-path device')
      .and_return("eth0:ethernet:connected:full:full:/dbus/dev0: office :uuid-1:/dbus/con0\n")

    expect(fact.value['eth0']['connection']).to eq(' office ')
  end

  it 'omits empty trailing connection fields for a disconnected device' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -e yes -c no -f device,type,state,ip4-connectivity,ip6-connectivity,dbus-path,connection,con-uuid,con-path device')
      .and_return("eth0:ethernet:disconnected:none:none:/dbus/dev0:::\n")

    expect(fact.value).to eq(
      'eth0' => {
        'type' => 'ethernet',
        'state' => 'disconnected',
        'ip4_connectivity' => 'none',
        'ip6_connectivity' => 'none',
        'dbus_path' => '/dbus/dev0',
      },
    )
  end

  it 'skips blank lines in nmcli output' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -e yes -c no -f device,type,state,ip4-connectivity,ip6-connectivity,dbus-path,connection,con-uuid,con-path device')
      .and_return("\neth0:ethernet:connected:full:full:/dbus/dev0:System eth0:uuid-1:/dbus/con0\n\n")

    expect(fact.value.keys).to eq(['eth0'])
  end

  it 'returns an empty hash when nmcli returns no devices' do
    allow(Facter::Core::Execution).to receive(:execute)
      .with('nmcli -t -e yes -c no -f device,type,state,ip4-connectivity,ip6-connectivity,dbus-path,connection,con-uuid,con-path device')
      .and_return('')

    expect(fact.value).to eq({})
  end

  it 'returns an empty hash when nmcli fails' do
    allow(Facter::Core::Execution).to receive(:execute)
      .and_raise(Puppet::ExecutionFailure, 'nmcli failed')

    expect(fact.value).to be_nil
  end
end
