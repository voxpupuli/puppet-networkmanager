# frozen_string_literal: true

require 'spec_helper'

Puppet::Provider.const_set(:NetworkmanagerConnectionState, Module.new) unless Puppet::Provider.const_defined?(:NetworkmanagerConnectionState, false)
require 'puppet/provider/networkmanager_connection_state/networkmanager_connection_state'

RSpec.describe Puppet::Provider::NetworkmanagerConnectionState::NetworkmanagerConnectionState do
  subject(:provider) { described_class.new }

  before do
    allow(Puppet::Util).to receive(:which).with('nmcli').and_return('/usr/bin/nmcli')
  end

  describe '#get' do
    before do
      allow(Puppet::Util::Execution).to receive(:execute)
        .with(%w[/usr/bin/nmcli -t -f name connection show]).and_return("old\nnew\n")
      allow(Puppet::Util::Execution).to receive(:execute)
        .with(%w[/usr/bin/nmcli -t -f name connection show --active]).and_return("old\n")
    end

    it 'returns all profiles when no filter is provided' do
      expect(provider.get(nil)).to contain_exactly(
        { name: 'old', state: 'active' },
        { name: 'new', state: 'inactive' },
      )
    end

    it 'returns all profiles for an empty filter' do
      expect(provider.get(nil, [])).to contain_exactly(
        { name: 'old', state: 'active' },
        { name: 'new', state: 'inactive' },
      )
    end

    it 'returns only the requested profile so other states are not cached early' do
      expect(provider.get(nil, ['new'])).to eq([{ name: 'new', state: 'inactive' }])
    end

    it 'returns no resource for a missing profile' do
      expect(provider.get(nil, ['missing'])).to eq([])
    end

    it 'propagates a failure to read connection state' do
      allow(Puppet::Util::Execution).to receive(:execute)
        .with(%w[/usr/bin/nmcli -t -f name connection show --active])
        .and_raise(Puppet::ExecutionFailure, 'NetworkManager is not running')

      expect { provider.get(nil) }.to raise_error(Puppet::ExecutionFailure, 'NetworkManager is not running')
    end

    it 'recognizes an active profile whose name contains an escaped colon' do
      allow(Puppet::Util::Execution).to receive(:execute)
        .with(%w[/usr/bin/nmcli -t -f name connection show]).and_return("office\\:wired\n")
      allow(Puppet::Util::Execution).to receive(:execute)
        .with(%w[/usr/bin/nmcli -t -f name connection show --active]).and_return("office\\:wired\n")

      expect(provider.get(nil, ['office:wired'])).to eq([{ name: 'office:wired', state: 'active' }])
    end
  end

  describe '#set' do
    it 'activates an inactive profile' do
      changes = {
        'office' => { is: { state: 'inactive' }, should: { state: 'active' } },
      }
      expect(Puppet::Util::Execution).to receive(:execute).with(%w[/usr/bin/nmcli connection up id office])

      provider.set(nil, changes)
    end

    it 'deactivates an active profile' do
      changes = {
        'office' => { is: { state: 'active' }, should: { state: 'inactive' } },
      }
      expect(Puppet::Util::Execution).to receive(:execute).with(%w[/usr/bin/nmcli connection down id office])

      provider.set(nil, changes)
    end

    it 'leaves profiles alone when they already have the requested state' do
      changes = {
        'office' => { is: { state: 'active' }, should: { state: 'active' } },
        'storage' => { is: { state: 'inactive' }, should: { state: 'inactive' } },
      }
      expect(Puppet::Util::Execution).not_to receive(:execute)

      provider.set(nil, changes)
    end

    it 'leaves a profile alone when no state is requested' do
      changes = {
        'office' => { is: { state: 'active' }, should: {} },
      }
      expect(Puppet::Util::Execution).not_to receive(:execute)

      provider.set(nil, changes)
    end

    it 'rejects a missing profile even when requesting inactive' do
      changes = {
        'missing' => { is: {}, should: { state: 'inactive' } },
      }
      expect(Puppet::Util::Execution).not_to receive(:execute)

      expect { provider.set(nil, changes) }.to raise_error(Puppet::Error, "Connection profile 'missing' does not exist")
    end

    it 'propagates an activation failure' do
      changes = {
        'office' => { is: { state: 'inactive' }, should: { state: 'active' } },
      }
      allow(Puppet::Util::Execution).to receive(:execute)
        .with(%w[/usr/bin/nmcli connection up id office]).and_raise(Puppet::ExecutionFailure, 'activation failed')

      expect { provider.set(nil, changes) }.to raise_error(Puppet::ExecutionFailure, 'activation failed')
    end
  end
end
