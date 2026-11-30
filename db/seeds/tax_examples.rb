# frozen_string_literal: true

# Demonstration configurations, not automatic tax advice or tax assignments
# for real organizations.
module TaxExamples
  def self.seed!(organization:)
    country = Country.find_by!(iso_alpha2: 'MX')
    vat = SatTax.current.find_by(code: '002')
    return unless vat&.allows_transfer

    [
      ['IVA16', 'IVA general 16%', 'rate', '0.16'],
      ['IVA00', 'IVA tasa cero', 'rate', '0'],
      ['IVAEX', 'IVA exento', 'exempt', nil]
    ].each do |code, name, factor_type, rate|
      next if Tax.with_deleted.exists?(organization:, code:)

      organization.taxes.create!(country:, sat_tax: vat, code:, name:, factor_type:, rate:)
    end
  end
end
