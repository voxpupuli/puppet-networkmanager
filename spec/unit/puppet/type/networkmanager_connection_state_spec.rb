# frozen_string_literal: true

require 'spec_helper'
require 'puppet/type/networkmanager_connection'
require 'puppet/type/networkmanager_connection_state'

RSpec.describe 'the networkmanager_connection_state type' do
  let(:type) { Puppet::Type.type(:networkmanager_connection_state) }
  let(:attributes) { type.type_definition.attributes }

  it 'loads' do
    expect(type).not_to be_nil
  end

  it 'uses the profile name as its namevar' do
    expect(attributes[:name][:behaviour]).to eq(:namevar)
  end

  it 'leaves state unmanaged unless it is declared' do
    expect(attributes[:state][:type]).to start_with('Optional[')
    expect(attributes[:state]).not_to have_key(:default)
  end

  # Without this feature the Resource API caches every profile's state on the
  # first lookup, and later resources would act on states read before earlier
  # resources in the catalog changed them.
  it 'fetches state per resource instead of caching all profiles' do
    expect(type.type_definition.feature?('simple_get_filter')).to be(true)
  end

  describe 'state' do
    %w[active inactive].each do |state|
      it "accepts #{state}" do
        expect { type.new(name: 'dummy0', state: state) }.not_to raise_error
      end
    end

    it 'may be omitted' do
      expect { type.new(name: 'dummy0') }.not_to raise_error
    end

    it 'rejects other values' do
      expect { type.new(name: 'dummy0', state: 'up') }.to raise_error(Puppet::Error, %r{state})
    end
  end

  describe 'autorequire' do
    let(:catalog) { Puppet::Resource::Catalog.new }
    let(:state_resource) { type.new(name: 'dummy0', state: 'active') }

    def connection(name)
      Puppet::Type.type(:networkmanager_connection).new(name: name)
    end

    it 'requires the networkmanager_connection with the same name' do
      profile = connection('dummy0')
      catalog.add_resource(state_resource, profile)

      relationships = state_resource.autorequire

      expect(relationships.size).to eq(1)
      expect(relationships.first.source).to eq(profile)
      expect(relationships.first.target).to eq(state_resource)
    end

    it 'does not require a networkmanager_connection with another name' do
      catalog.add_resource(state_resource, connection('dummy1'))

      expect(state_resource.autorequire).to be_empty
    end

    it 'requires nothing when the profile is not managed in the catalog' do
      catalog.add_resource(state_resource)

      expect(state_resource.autorequire).to be_empty
    end
  end
end
