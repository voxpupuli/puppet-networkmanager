# frozen_string_literal: true

module PuppetX
  module Voxpupuli
    module Networkmanager
      # Shared helpers for interacting with nmcli.
      module Nmcli
        module_function

        # Decode one terse tabular row with nmcli's default escaping enabled,
        # preserving whitespace and empty fields.
        # Only escaped colons and backslashes are decoded; other backslashes
        # are preserved. An optional line ending is removed.
        # This parser is not intended for nmcli's multiline key:value output.
        #
        # @param row [String] One row of terse tabular output.
        # @return [Array<String>] Decoded column values.
        #
        # @example Parse a profile name and UUID
        #   parse_tabular_row('office\:wired:1234') # => ['office:wired', '1234']
        def parse_tabular_row(row)
          fields = [String.new]
          escaped = false

          row.chomp.each_char do |character|
            if escaped
              fields.last << '\\' unless [':', '\\'].include?(character)
              fields.last << character
              escaped = false
            elsif character == '\\'
              escaped = true
            elsif character == ':'
              fields << String.new
            else
              fields.last << character
            end
          end

          fields.last << '\\' if escaped
          fields
        end

        # Lists NetworkManager connections by name, optionally limited to active connections.
        # This method executes the `nmcli connection show` command.
        #
        # @param active_only [Boolean] Return only active connections when true; all connections by default.
        # @return [Array<String>] An array of connection names.
        #
        # @example List profile names
        #   list_connections
        #
        def list_connections(active_only: false)
          args = %w[-t -f name connection show]
          args << '--active' if active_only

          nmcli(*args).each_line.filter_map do |line|
            next if line.chomp.empty?

            parse_tabular_row(line).first
          end
        end

        # Executes the `nmcli` command with the specified arguments.
        # This method uses Puppet's `Puppet::Util::Execution.execute` to run the command.
        #
        # @param args [Array<String>] The arguments to pass to `nmcli`.
        # @return [String] The output of the command.
        #
        # @example Run nmcli with argv arguments
        #   nmcli('connection', 'show', 'lan0')
        #
        def nmcli(*args)
          command = Puppet::Util.which('nmcli')
          raise Puppet::Error, 'Unable to find nmcli in PATH' unless command

          Puppet::Util::Execution.execute([command] + args)
        end
      end
    end
  end
end
