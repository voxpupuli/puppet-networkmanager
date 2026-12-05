# frozen_string_literal: true

require_relative '../../../puppet_x/voxpupuli/networkmanager/nmcli'

# Implementation for the networkmanager_connection_state type using the Resource API.
class Puppet::Provider::NetworkmanagerConnectionState::NetworkmanagerConnectionState
  include PuppetX::Voxpupuli::Networkmanager::Nmcli

  # The `get` method retrieves the current connection state of NetworkManager connection profiles.
  # It is called by Puppet to determine the "is" state of resources.
  #
  # @param _context [Puppet::ResourceApi::BaseContext] Unused context.
  # @param names [Array<String>, nil] Profile names to fetch; nil or empty fetches all profiles.
  # @return [Array<Hash>] An array of hashes representing the current state of connections.
  #
  def get(_context, names = nil)
    active_connections = list_connections(active_only: true)
    connections = list_connections

    # Avoid caching other profiles' states before earlier resources can change them.
    connections &= names if names && !names.empty?

    connections.map do |connection_profile|
      {
        name: connection_profile,
        state: active_connections.include?(connection_profile) ? 'active' : 'inactive',
      }
    end
  end

  def set(_context, changes)
    changes.each do |name, change|
      current_state = change.dig(:is, :state)
      desired_state = change.dig(:should, :state)

      next if desired_state.nil?

      raise Puppet::Error, "Connection profile '#{name}' does not exist" if current_state.nil?

      next if current_state == desired_state

      case desired_state
      when 'active'
        nmcli('connection', 'up', 'id', name)
      when 'inactive'
        nmcli('connection', 'down', 'id', name)
      end
    end

    nil
  end
end
