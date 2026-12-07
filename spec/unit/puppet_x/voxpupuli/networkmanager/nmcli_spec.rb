# frozen_string_literal: true

require 'spec_helper'
require 'puppet_x/voxpupuli/networkmanager/nmcli'

RSpec.describe PuppetX::Voxpupuli::Networkmanager::Nmcli do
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
