# NetworkManager module for Puppet


[![Build Status](https://github.com/voxpupuli/puppet-networkmanager/workflows/CI/badge.svg)](https://github.com/voxpupuli/puppet-networkmanager/actions?query=workflow%3ACI)
[![Release](https://github.com/voxpupuli/puppet-networkmanager/actions/workflows/release.yml/badge.svg)](https://github.com/voxpupuli/puppet-networkmanager/actions/workflows/release.yml)
[![Puppet Forge](https://img.shields.io/puppetforge/v/puppet/networkmanager.svg)](https://forge.puppetlabs.com/puppet/networkmanager)
[![Puppet Forge - downloads](https://img.shields.io/puppetforge/dt/puppet/networkmanager.svg)](https://forge.puppetlabs.com/puppet/networkmanager)
[![Puppet Forge - endorsement](https://img.shields.io/puppetforge/e/puppet/networkmanager.svg)](https://forge.puppetlabs.com/puppet/networkmanager)
[![License](https://img.shields.io/badge/license-AGPL--3.0-blue.svg)](LICENSE)
[![Sponsored by betadots GmbH](https://img.shields.io/badge/Sponsored%20by-betadots%20GmbH-blue.svg)](https://www.betadots.de)

Manage NetworkManager packages, services, configuration files, and connection
profiles with Puppet.

> ⚠️ This module is under active development and is not yet recommended for
> production use.

> **AI usage disclosure:** Significant parts of this module have been written
> or refactored with the assistance of large language models (LLMs). Human
> contributors remain responsible for reviewing, understanding, testing, and
> maintaining all submitted code.

> **Contributor note:** AI agents and contributors using AI-assisted tooling
> must follow the repository-specific instructions in [AGENTS.md](AGENTS.md).

## Features

- Install the NetworkManager package.
- Manage the main NetworkManager service.
- Optionally manage the wait-online and dispatcher services.
- Optionally generate `NetworkManager.conf` from a hash.
- Create, update, and remove NetworkManager connection profiles through
  `nmcli`.
- Activate and deactivate connection profiles with `networkmanager_connection_state`.
- Manage IPv4 and IPv6 addresses, DNS servers, gateways, and static routes.
- Reapply profile changes to an active device without reconnecting it. 🔄
- Reject redundant connected routes and duplicate default-route declarations.

## Usage

### Include the main class

```puppet
include networkmanager
```

By default, the class:

- installs the `NetworkManager` package (`network-manager` on Debian and Ubuntu);
- enables and starts the `NetworkManager` service;
- does not manage `/etc/NetworkManager/NetworkManager.conf`;
- does not manage the wait-online or dispatcher services.

On Debian, interfaces defined in `/etc/network/interfaces` stay under ifupdown
control unless NetworkManager's `ifupdown` plugin is configured otherwise.

On Ubuntu, netplan decides which backend manages each interface. Ubuntu Server
uses systemd-networkd by default, so set `renderer: NetworkManager` in netplan
for interfaces that NetworkManager should manage.

### Manage NetworkManager.conf

The `networkmanager` class converts its `options` hash to INI format
using `puppet/extlib`.

```puppet
class { 'networkmanager':
  manage_nm_config => true,
  config_file      => '/etc/NetworkManager/NetworkManager.conf',
  options          => {
    'main' => {
      'plugins' => 'keyfile',
    },
    'logging' => {
      'level'   => 'INFO',
      'domains' => 'ALL',
    },
  },
}
```

## Managing connection profiles

The custom `networkmanager_connection` resource uses `nmcli connection` to
read and modify persistent NetworkManager profiles.

### Static IPv4 connection

```puppet
networkmanager_connection { 'lan0':
  ensure          => 'present',
  type            => '802-3-ethernet',
  device          => 'enp1s0',
  ipv4_method     => 'manual',
  ipv4_addresses  => ['192.0.2.10/24'],
  ipv4_dns        => ['1.1.1.1', '8.8.8.8'],
  ipv4_dns_search => ['corp.com', 'ratchets.com'],
  ipv4_gateway    => '192.0.2.1',
  ipv4_routes     => [],
  ipv6_method     => 'ignore',
  reapply         => true,
}
```

An empty route array explicitly removes all additional static routes. It is
normalized by the provider and is therefore idempotent.

If static routes should not be managed, omit `ipv4_routes` or `ipv6_routes`
instead.

### Additional static routes

```puppet
networkmanager_connection { 'lan0':
  ensure         => 'present',
  type           => '802-3-ethernet',
  device         => 'enp1s0',
  ipv4_method    => 'manual',
  ipv4_addresses => ['192.0.2.10/24'],
  ipv4_gateway   => '192.0.2.1',
  ipv4_routes    => [
    {
      destination => '198.51.100.0/24',
      next_hop    => '192.0.2.254',
      metric      => 100,
      source      => '192.0.2.10',
    },
    {
      destination => '203.0.113.0/24',
      next_hop    => '192.0.2.254',
      metric      => 200,
    },
  ],
  ipv6_method    => 'ignore',
  reapply        => true,
}
```

The `next_hop`, `metric`, and `source` fields are optional. The metric applies
to the individual route. `source` sets NetworkManager's `src` route attribute
and selects the preferred source address for traffic using that route.

### Automatic connection and default routes

Control whether a connection activates automatically, its priority relative to
other eligible connections, and whether it may provide a default route.
Setting `autoconnect => false` also prevents automatic activation during profile creation.
New profiles are created with all declared settings in a single command, so
automatic activation uses the intended configuration from the start.

```puppet
networkmanager_connection { 'storage':
  ensure               => present,
  type                 => '802-3-ethernet',
  device               => 'enp3s0',
  ipv4_method          => manual,
  ipv4_addresses       => ['192.0.2.2/30'],
  ipv4_never_default   => true,
  ipv6_never_default   => true,
  autoconnect          => true,
  autoconnect_priority => 100,
}
```

### IPv6 connection and routes

```puppet
networkmanager_connection { 'ipv6-lan':
  ensure          => 'present',
  type            => '802-3-ethernet',
  device          => 'enp2s0',
  ipv4_method     => 'disabled',
  ipv6_method     => 'manual',
  ipv6_addresses  => ['2001:db8:1::10/64'],
  ipv6_dns        => ['2001:4860:4860::8888'],
  ipv6_dns_search => ['corp.com', 'ratchets.com'],
  ipv6_gateway    => '2001:db8:1::1',
  ipv6_routes     => [
    {
      destination => '2001:db8:2::/64',
      next_hop    => '2001:db8:1::fe',
      metric      => 100,
      source      => '2001:db8:1::10',
    },
  ],
  reapply         => true,
}
```

### Dummy interface

Dummy interfaces provide virtual network devices without a physical
connection. They are useful for assigning stable service addresses
or router IDs independently of physical network interfaces.

```puppet
networkmanager_connection { 'dummy0':
  ensure         => present,
  type           => 'dummy',
  device         => 'dummy0',
  ipv4_method    => 'manual',
  ipv4_addresses => ['192.0.2.1/32'],
  ipv6_method    => 'disabled',
}
```

### Activate or deactivate a connection

Use `networkmanager_connection_state` to manage a profile's runtime state.
For example, activate the dummy profile above:

```puppet
networkmanager_connection_state { 'dummy0':
  state => active,
}
```

Set `state => inactive` to deactivate it without deleting the profile. This
resource does not change `autoconnect`; use `autoconnect => false` on the
connection profile to prevent automatic activation.

The profile must exist. When a `networkmanager_connection` resource with the
same name is in the catalog, Puppet automatically manages it before applying
the requested state.

### Remove a connection

```puppet
networkmanager_connection { 'old-connection':
  ensure => 'absent',
}
```

## Routing rules

`ipv4_routes` and `ipv6_routes` are intended only for additional static
routes.

Do not declare the directly connected network. NetworkManager creates that
route automatically from the configured address:

```puppet
# Incorrect: 192.0.2.0/24 is already implied by 192.0.2.10/24.
ipv4_addresses => ['192.0.2.10/24'],
ipv4_routes    => [
  {
    destination => '192.0.2.0/24',
    next_hop    => '0.0.0.0',
  },
],
```

Do not define the default route in both `ipv4_gateway` and `ipv4_routes`:

```puppet
# Incorrect: these settings describe the same default route twice.
ipv4_gateway => '192.0.2.1',
ipv4_routes  => [
  {
    destination => '0.0.0.0/0',
    next_hop    => '192.0.2.1',
  },
],
```

Use `ipv4_gateway` or an explicit `0.0.0.0/0` route, but not both. The same
rule applies to `ipv6_gateway` and `::/0`.

The provider validates these conflicts before running `nmcli` and raises a
Puppet error instead of applying an ambiguous profile.

## Testing 🧪

Run the unit tests and syntax checks:

```shell
bundle exec rake spec
bundle exec rake syntax
```

Run the Vagrant test environment:

```shell
vagrant up
vagrant ssh
sudo -i
/opt/puppetlabs/bin/puppet apply /vagrant/test/example.pp
```

Run the same command a second time to verify idempotency. It should report no
changes. Inspect the resulting profile and routes:

```shell
nmcli connection show br-test
nmcli -f ipv4.routes connection show br-test
nmcli device status
```

The example creates an unused bridge first, which safely exercises profile creation and route parsing.
The Vagrant NAT interface remains available for SSH.
It is also possible to configure the enp0s9 interface and test with this.
See `test/example.pp` for details.

## Development status

The provider writes supported profile properties with `nmcli connection add`
or `nmcli connection modify`. When updating an existing profile, `reapply => true`
also runs `nmcli device reapply`; creating a profile does not trigger reapply.
It does not yet expose every NetworkManager setting or connection type
specific property.

Contributions and focused test cases are welcome. 🛠️
