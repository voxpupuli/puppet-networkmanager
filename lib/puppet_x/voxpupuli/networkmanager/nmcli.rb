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
      end
    end
  end
end
