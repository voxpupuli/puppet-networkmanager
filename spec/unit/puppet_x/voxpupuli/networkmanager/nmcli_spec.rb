# frozen_string_literal: true

require 'spec_helper'
require 'puppet_x/voxpupuli/networkmanager/nmcli'

RSpec.describe PuppetX::Voxpupuli::Networkmanager::Nmcli do
  describe '.list_connections' do
    it 'filters blank entries from nmcli output' do
      allow(described_class).to receive(:nmcli).with('-t', '-f', 'name', 'connection', 'show').and_return("foo\n\nbar\n\n")

      expect(described_class.list_connections).to eq(%w[foo bar])
    end

    it 'preserves spaces belonging to profile names' do
      allow(described_class).to receive(:nmcli).with('-t', '-f', 'name', 'connection', 'show').and_return(" bar \n")

      expect(described_class.list_connections).to eq([' bar '])
    end

    it 'decodes escaped colons and backslashes in profile names' do
      # A single-quoted heredoc preserves nmcli's escaping literally.
      allow(described_class).to receive(:nmcli).with('-t', '-f', 'name', 'connection', 'show').and_return(<<~'OUTPUT')
        office\:wired
        office\\wired
      OUTPUT

      expect(described_class.list_connections).to eq(['office:wired', 'office\\wired'])
    end

    it 'queries only active connections when requested' do
      allow(described_class).to receive(:nmcli)
        .with('-t', '-f', 'name', 'connection', 'show', '--active')
        .and_return("office\n")

      expect(described_class.list_connections(active_only: true)).to eq(['office'])
    end
  end

  describe '.parse_tabular_row' do
    it 'splits unescaped column separators' do
      expect(described_class.parse_tabular_row('office:1234:ethernet')).to eq(%w[office 1234 ethernet])
    end

    it 'decodes escaped colons within fields' do
      expect(described_class.parse_tabular_row('office\:wired:1234')).to eq(['office:wired', '1234'])
    end

    it 'decodes escaped backslashes within fields' do
      expect(described_class.parse_tabular_row('office\\\\wired:1234')).to eq(['office\\wired', '1234'])
    end

    it 'recognizes a separator after an escaped backslash' do
      expect(described_class.parse_tabular_row('office\\\\:1234')).to eq(['office\\', '1234'])
    end

    it 'decodes an escaped backslash followed by an escaped colon' do
      expect(described_class.parse_tabular_row('office\\\\\\:wired:1234')).to eq(['office\\:wired', '1234'])
    end

    it 'preserves leading, intermediate and trailing empty fields' do
      expect(described_class.parse_tabular_row(':office::1234:')).to eq(['', 'office', '', '1234', ''])
    end

    it 'returns one empty field for an empty row' do
      expect(described_class.parse_tabular_row('')).to eq([''])
    end

    it 'preserves whitespace and Unicode in field values' do
      expect(described_class.parse_tabular_row(" café\t : 1234 ")).to eq([" café\t ", ' 1234 '])
    end

    it 'removes a line ending without stripping field whitespace' do
      expect(described_class.parse_tabular_row("office :1234:\n")).to eq(['office ', '1234', ''])
      expect(described_class.parse_tabular_row("office :1234:\r\n")).to eq(['office ', '1234', ''])
    end

    it 'preserves unknown escape sequences and a trailing backslash' do
      expect(described_class.parse_tabular_row('office\q:1234\\')).to eq(['office\q', '1234\\'])
    end
  end
end
