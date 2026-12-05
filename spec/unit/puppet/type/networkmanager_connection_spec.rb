# frozen_string_literal: true

require 'spec_helper'
require 'puppet/type/networkmanager_connection'

RSpec.describe 'the networkmanager_connection type' do
  let(:properties) do
    Puppet::Type.type(:networkmanager_connection).type_definition.attributes.reject do |name, options|
      name == :ensure || %i[parameter namevar read_only].include?(options[:behaviour])
    end
  end

  it 'loads' do
    expect(Puppet::Type.type(:networkmanager_connection)).not_to be_nil
  end

  it 'requires all properties except ensure to be optional' do
    non_optional = properties.reject do |_name, options|
      options[:type].start_with?('Optional[')
    end

    expect(non_optional.keys).to be_empty
  end

  it 'does not define defaults for optional properties' do
    with_defaults = properties.select do |_name, options|
      options[:type].start_with?('Optional[') && options.key?(:default)
    end

    expect(with_defaults.keys).to be_empty
  end
end
