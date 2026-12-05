# frozen_string_literal: true

require 'spec_helper_acceptance'
require 'shellwords'

describe 'networkmanager_connection puppet resource' do
  before do
    apply_manifest('include networkmanager', catch_failures: true)
  end

  it 'lists and inspects an existing connection' do
    result = shell('puppet resource networkmanager_connection')

    connection = result.stdout[%r{networkmanager_connection \{ '([^']+)':}, 1]
    expect(connection).not_to be_nil

    result = shell("puppet resource networkmanager_connection #{Shellwords.escape(connection)}")
    expect(result.stdout).to include("networkmanager_connection { '#{connection}':")
  end
end
