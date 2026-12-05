# frozen_string_literal: true

require 'puppet/resource_api'

Puppet::ResourceApi.register_type(
  name: 'networkmanager_connection_state',

  docs: <<~EOS,
    @summary Manages whether a NetworkManager connection profile is active.

    Activates or deactivates an existing connection profile with
    `nmcli connection up` and `nmcli connection down`. Only the runtime state is
    managed. The profile's persistent settings, including `autoconnect`, are not
    changed, so NetworkManager can activate an inactive profile again, for
    example after a reboot, unless `autoconnect => false` is set on the
    `networkmanager_connection` resource.

    The profile must already exist. When a `networkmanager_connection` resource
    with the same name is in the catalog, Puppet applies it first.

    @example Create a profile and activate it
      networkmanager_connection { 'dummy0':
        ensure      => present,
        type        => dummy,
        device      => 'dummy0',
        autoconnect => false,
      }
      networkmanager_connection_state { 'dummy0':
        state => active,
      }

    @example Deactivate an existing profile without deleting it
      networkmanager_connection_state { 'storage':
        state => inactive,
      }
  EOS

  features: ['simple_get_filter'],

  autorequire: {
    'networkmanager_connection' => '$name',
  },

  attributes: {
    name: {
      type: 'String',
      desc: 'The name of the NetworkManager connection profile.',
      behaviour: :namevar,
    },

    state: {
      type: 'Optional[Enum[active, inactive]]',
      desc: 'Desired runtime activation state.',
    },
  },
)
