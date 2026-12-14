# frozen_string_literal: true

require 'puppet/resource_api'

Puppet::ResourceApi.register_type(
  name: 'networkmanager_connection',
  docs: <<~EOS,
    @summary a networkmanager_connection type
    @example Create an inactive Ethernet profile with static IPv4 settings
      networkmanager_connection { 'lab-lan':
        ensure         => 'present',
        type           => '802-3-ethernet',
        device         => 'enp0s8',
        ipv4_method    => 'manual',
        ipv4_addresses => ['192.0.2.10/24'],
        ipv4_gateway   => '192.0.2.1',
        ipv4_dns       => ['192.0.2.53'],
        ipv6_method    => 'disabled',
        reapply        => false,
      }

    This type provides Puppet with the capabilities to manage NetworkManager connections.
  EOS
  features: ['simple_get_filter'],
  attributes: {
    ensure: {
      type:    'Enum[present, absent]',
      desc:    'Whether this networkmanager_connection should exist on the target system.',
      default: 'present',
    },

    name: {
      type: 'String',
      desc: 'The name of the NetworkManager connection.',
      behaviour: :namevar,
    },

    type: {
      type: 'Optional[Enum[ethernet, "802-3-ethernet", loopback, dummy, wifi, vpn, bridge, bond, vlan]]',
      desc: 'The type of the connection (e.g., ethernet, wifi, vpn). Required when creating a new connection.',
    },

    device: {
      type: 'Optional[String]',
      desc: 'The network interface this connection applies to (optional).',
    },

    reapply: {
      type: 'Boolean',
      desc: 'Whether to run an immediate runtime reapply on the device after profile changes.',
      default: false,
      behaviour: :parameter,
    },

    autoconnect: {
      type: 'Optional[Boolean]',
      desc: 'Whether or not the connection should be automatically connected by NetworkManager when the resources for the connection are available.',
    },

    autoconnect_priority: {
      type: 'Optional[Integer[-999, 999]]',
      desc: 'Priority used when selecting between connections eligible for automatic activation.',
    },

    ipv4_method: {
      type: 'Optional[Enum[auto, manual, disabled, ignore]]',
      desc: 'The IPv4 configuration method (e.g., auto, manual, disabled, ignore).',
    },

    ipv4_addresses: {
      type: 'Optional[Array[Pattern[/\\A\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\/\\d{1,2}\\z/]]]',
      desc: 'An array of static IPv4 addresses (e.g., ["192.168.1.10/24", "192.168.1.11/24"]).',
    },

    ipv4_dns: {
      type: 'Optional[Array[Pattern[/\\A\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\z/]]]',
      desc: 'An array of DNS servers (e.g., ["8.8.8.8"]).',
    },

    ipv4_dns_search: {
      type: 'Optional[Array[String[1]]]',
      desc: 'An array of DNS search domains, e.g. ["corp.com", "ratchets.com"]',
    },

    ipv4_gateway: {
      type: 'Optional[Pattern[/\\A\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\z/]]',
      desc: 'The IPv4 gateway address (e.g., "192.168.0.1").',
    },

    ipv4_routes: {
      type: 'Optional[Array[Struct[{destination => Pattern[/\\A\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\/\\d{1,2}\\z/], Optional[next_hop] => Pattern[/\\A\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\z/], Optional[metric] => Integer[0], Optional[source] => Pattern[/\\A\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\z/]}]]]',
      desc: 'Additional static IPv4 routes with optional preferred source addresses. Do not declare the connected network from ipv4_addresses or a default route already represented by ipv4_gateway.',
    },

    ipv4_never_default: {
      type: 'Optional[Boolean]',
      desc: 'Prevent NetworkManager from assigning an IPv4 default route to this connection.',
    },

    ipv6_method: {
      type: 'Optional[Enum[auto, manual, disabled, ignore]]',
      desc: 'The IPv6 configuration method (e.g., auto, manual, disabled, ignore).',
    },

    ipv6_addresses: {
      type: 'Optional[Array[String[1]]]',
      desc: 'An array of static IPv6 addresses (e.g., ["2001:db8::1/64", "2001:db8::2/64"]).',
    },

    ipv6_dns: {
      type: 'Optional[Array[String[1]]]',
      desc: 'An array of IPv6 DNS servers (e.g., ["2001:4860:4860::8888"]).',
    },

    ipv6_dns_search: {
      type: 'Optional[Array[String[1]]]',
      desc: 'An array of IPv6 DNS search domains, e.g. ["corp.com", "ratchets.com"]',
    },

    ipv6_gateway: {
      type: 'Optional[String[1]]',
      desc: 'The IPv6 gateway address (e.g., "2001:db8::1").',
    },

    ipv6_routes: {
      type: 'Optional[Array[Struct[{destination => String[1], Optional[next_hop] => String[1], Optional[metric] => Integer[0], Optional[source] => String[1]}]]]',
      desc: 'Additional static IPv6 routes with optional preferred source addresses. Do not declare the connected network from ipv6_addresses or a default route already represented by ipv6_gateway.',
    },

    ipv6_never_default: {
      type: 'Optional[Boolean]',
      desc: 'Prevent NetworkManager from assigning an IPv6 default route to this connection.',
    },

    general_state: {
      type:      'Enum[activated, unknown, down, connecting, connected, disconnecting]',
      desc:      'The read-only runtime state of the connection as reported by nmcli.',
      behaviour: :read_only,
    },
  },
)
