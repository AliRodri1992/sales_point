# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SatTax, type: :model do
  it 'uses the official tax catalog structure' do
    expect(build(:sat_tax)).to be_valid
    expect(described_class.column_names).to include('description', 'allows_transfer', 'allows_withholding')
    expect(described_class.column_names).not_to include('tax_type', 'factor_type', 'priority', 'applies_to')
  end

  it 'requires a three-digit code and description' do
    tax = build(:sat_tax, code: 'ABC', description: nil)
    expect(tax).not_to be_valid
    expect(tax.errors[:code]).to be_present
    expect(tax.errors[:description]).to be_present
  end

  it 'excludes archived, inactive and expired records from current entries' do
    current = create(:sat_tax)
    inactive = create(:sat_tax, status: false)
    archived = create(:sat_tax, :deleted)
    expired = create(:sat_tax, valid_to: Date.yesterday)
    expect(described_class.current).to include(current)
    expect(described_class.current).not_to include(inactive, archived, expired)
  end

  it 'rejects inverted validity dates' do
    tax = build(:sat_tax, valid_from: Date.current, valid_to: Date.yesterday)
    expect(tax).not_to be_valid
    expect(tax.errors[:valid_to]).to be_present
  end
end
