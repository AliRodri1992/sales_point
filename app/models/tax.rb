# frozen_string_literal: true

class Tax < ApplicationRecord
  include SatCatalogValidity

  belongs_to :organization
  belongs_to :country
  belongs_to :sat_tax, optional: true
  belongs_to :sat_tax_rate, optional: true
  has_many :products, dependent: :restrict_with_exception

  enum :tax_type, { transfer: 'transfer', withheld: 'withheld' }, validate: true
  enum :factor_type, { rate: 'rate', quota: 'quota', exempt: 'exempt' }, prefix: true, validate: true

  validates :code, presence: true, length: { maximum: 50 },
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
    if country&.iso_alpha2 != 'MX'
      errors.add(:sat_tax, :invalid) if sat_tax_id.present?
      errors.add(:sat_tax_rate, :invalid) if sat_tax_rate_id.present?
      return
    end

    unless sat_tax&.status && sat_tax.valid_for_date?(valid_from || Date.current)
      errors.add(:sat_tax, :invalid)
      return
    end

    allowed = transfer? ? sat_tax.allows_transfer : sat_tax.allows_withholding
    errors.add(:sat_tax, :invalid) unless allowed
  end

  def fiscal_rate_reference
    return if sat_tax_rate_id.blank?

    reference = sat_tax_rate
    unless reference && sat_tax && reference.status && reference.valid_for_date?(valid_from || Date.current)
      errors.add(:sat_tax_rate, :invalid)
      return
    end

    factor = { 'rate' => 'Tasa', 'quota' => 'Cuota', 'exempt' => 'Exento' }.fetch(factor_type, nil)
    unless reference.tax_code == sat_tax.code && reference.factor_type == factor && reference.tax_type == tax_type
      errors.add(:sat_tax_rate, :invalid)
      return
    end

    return if rate.nil?

    errors.add(:rate, :invalid) if reference.minimum_rate && rate < reference.minimum_rate
    errors.add(:rate, :invalid) if reference.maximum_rate && rate > reference.maximum_rate
  end
end
