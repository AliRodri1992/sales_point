# frozen_string_literal: true

# Reference snapshot of c_TasaOCuota (CFDI 4.0), normalized to one row per
# permitted direction. Sources and limitations are documented in data/sat/README.md.
module SatTaxRateData
  IEPS_BOTH = %w[0.265000 0.300000 0.530000 0.500000 1.600000 0.304000
                 0.250000 0.090000 0.080000 0.070000 0.060000].freeze
  IEPS_TRANSFER = %w[0.030000 0.000000].freeze
  IVA_TRANSFER = %w[0.000000 0.080000 0.160000].freeze

  def self.seed!
    SeedConsole.track('Tasas y cuotas SAT', SatTaxRate) do
      seed_fixed('002', IVA_TRANSFER, %w[transfer])
      seed_fixed('003', IEPS_BOTH, %w[transfer withheld])
      seed_fixed('003', IEPS_TRANSFER, %w[transfer])
      seed_ranges
    end
  end

  def self.seed_fixed(tax_code, values, directions)
    values.product(directions).each do |maximum, direction|
      insert(tax_code:, factor_type: 'Tasa', tax_type: direction, minimum_rate: nil,
             maximum_rate: maximum, fixed_rate: true, valid_from: Date.new(2022, 1, 1))
    end
  end

  def self.seed_ranges
    insert(tax_code: '002', factor_type: 'Tasa', tax_type: 'withheld', minimum_rate: '0.000000',
           maximum_rate: '0.160000', fixed_rate: false, valid_from: Date.new(2022, 1, 1))
    insert(tax_code: '001', factor_type: 'Tasa', tax_type: 'withheld', minimum_rate: '0.000000',
           maximum_rate: '0.350000', fixed_rate: false, valid_from: Date.new(2022, 1, 1))
    %w[transfer withheld].each do |direction|
      insert(tax_code: '003', factor_type: 'Cuota', tax_type: direction, minimum_rate: '0.000000',
             maximum_rate: '72.160500', fixed_rate: false, valid_from: Date.new(2026, 1, 1))
    end
  end

  def self.insert(**attributes)
    tax = SatTax.current.find_by(code: attributes[:tax_code])
    return unless tax && SatFactorType.current.exists?(code: attributes[:factor_type])

    return if equivalent?(attributes)

    key = catalog_key(attributes)
    return if SatTaxRate.with_deleted.exists?(catalog_key: key)

    SatTaxRate.create!(**attributes, catalog_key: key, description: "#{tax.description} · #{key}")
  end

  def self.equivalent?(attributes)
    scope = SatTaxRate.with_deleted.where(attributes.except(:minimum_rate, :valid_from))
    minimum = attributes[:minimum_rate]
    return scope.where(minimum_rate: minimum).exists? unless attributes[:fixed_rate]

    scope.where(minimum_rate: [nil, attributes[:maximum_rate]]).exists?
  end

  def self.catalog_key(attributes)
    fields = attributes.values_at(:tax_code, :factor_type, :tax_type, :minimum_rate, :maximum_rate)
    fields.compact.join('/')
  end

  private_class_method :seed_fixed, :seed_ranges, :insert, :equivalent?, :catalog_key
end
