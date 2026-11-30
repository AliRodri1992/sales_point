# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Tax, type: :model do
  let(:organization) { create(:organization) }
  let(:country) do
    Country.find_or_create_by!(iso_alpha2: 'MX') do |record|
      record.assign_attributes(name: 'México', iso_alpha3: 'MEX', iso_numeric: '484')
    end
  end
  let(:vat) { create(:sat_tax, code: '002', allows_transfer: true) }

  def build_tax(**attributes)
    defaults = { organization:, country:, sat_tax: vat, code: 'IVA16', name: 'IVA 16%', rate: '0.16' }
    described_class.new(defaults.merge(attributes))
  end

  it 'assigns an operational tax to products' do
    tax = build_tax
    tax.save!
    expect(create(:product, organization:, tax:).reload.tax).to eq(tax)
  end

  it 'rejects taxes belonging to another organization' do
    tax = build_tax
    tax.save!
    expect(build(:product, tax:)).not_to be_valid
  end

  it 'distinguishes an exempt tax from a zero rate' do
    expect(build_tax(rate: 0)).to be_valid
    expect(build_tax(factor_type: 'exempt', rate: nil)).to be_valid
    expect(build_tax(factor_type: 'exempt', rate: 0)).not_to be_valid
  end

  it 'rejects a missing SAT reference for Mexico' do
    expect(build_tax(sat_tax: nil)).not_to be_valid
  end
  it 'requires exact equality for fixed SAT rates with no minimum' do
    reference = SatTaxRate.create!(catalog_key: 'IVA16', description: 'IVA', tax_code: '002',
                                   factor_type: 'Tasa', tax_type: 'transfer', fixed_rate: true,
                                   maximum_rate: '0.16')
    expect(build_tax(sat_tax_rate: reference)).to be_valid
    expect(build_tax(sat_tax_rate: reference, rate: '0.08')).not_to be_valid
  end
end
