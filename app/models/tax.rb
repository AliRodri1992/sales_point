# frozen_string_literal: true

class Tax < ApplicationRecord
  include SatCatalogValidity
  include CatalogCodeAllocation

  CODE_PREFIX = 'IMP'

  attr_readonly :code

  belongs_to :organization
  belongs_to :country
  belongs_to :sat_tax, optional: true
  belongs_to :sat_tax_rate, optional: true
  has_many :products, dependent: :restrict_with_exception

  enum :tax_type, { transfer: 'transfer', withheld: 'withheld' }, validate: true
  enum :factor_type, { rate: 'rate', quota: 'quota', exempt: 'exempt' }, prefix: true, validate: true

  validates :code, allow_blank: true, length: { maximum: 50 },
                   uniqueness: { scope: :organization_id, case_sensitive: false,
                                 conditions: -> { where(deleted_at: nil) } }
  validates :name, presence: true, length: { maximum: 100 }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :price_included, inclusion: { in: [true, false] }
  validates :rate, absence: true, if: :factor_type_exempt?
  validates :rate, presence: true, numericality: { greater_than_or_equal_to: 0 }, unless: :factor_type_exempt?
  validate :fiscal_reference
  validate :fiscal_rate_reference

  normalizes :code, with: ->(value) { value.strip.upcase }
  normalizes :name, with: ->(value) { value.strip }

  def active?
    status && deleted_at.nil?
  end

  private

  def fiscal_reference
    return validate_non_mexican_reference unless country&.iso_alpha2 == 'MX'

    errors.add(:sat_tax, :invalid) unless valid_sat_tax?
  end

  def validate_non_mexican_reference
    errors.add(:sat_tax, :invalid) if sat_tax_id.present?
    errors.add(:sat_tax_rate, :invalid) if sat_tax_rate_id.present?
  end

  def valid_sat_tax?
    return false unless current_fiscal_reference?(sat_tax)

    transfer? ? sat_tax.allows_transfer : sat_tax.allows_withholding
  end

  def current_fiscal_reference?(reference)
    reference&.status && reference.valid_for_date?(valid_from || Date.current)
  end

  def fiscal_rate_reference
    return if sat_tax_rate_id.blank?

    unless valid_sat_rate_reference?
      errors.add(:sat_tax_rate, :invalid)
      return
    end

    validate_rate_bounds
  end

  def valid_sat_rate_reference?
    return false unless sat_tax && current_fiscal_reference?(sat_tax_rate)

    sat_tax_rate.tax_code == sat_tax.code && sat_tax_rate.factor_type == sat_factor &&
      sat_tax_rate.tax_type == tax_type
  end

  def sat_factor
    { 'rate' => 'Tasa', 'quota' => 'Cuota', 'exempt' => 'Exento' }[factor_type]
  end

  def validate_rate_bounds
    return if rate.nil?
    return validate_fixed_rate if sat_tax_rate.fixed_rate?

    minimum = sat_tax_rate.minimum_rate
    maximum = sat_tax_rate.maximum_rate
    errors.add(:rate, :invalid) if minimum && rate < minimum
    errors.add(:rate, :invalid) if maximum && rate > maximum
  end

  def validate_fixed_rate
    errors.add(:rate, :invalid) unless rate == sat_tax_rate.maximum_rate
  end
end
