# frozen_string_literal: true

class Client < ApplicationRecord
  include HasPolymorphicNotes

  MAX_CREDIT_LIMIT = BigDecimal('9999999999.99')

  OWNED_PHONE = 'EXISTS (SELECT 1 FROM clients WHERE clients.id = phones.phoneable_id ' \
                'AND clients.organization_id = phones.organization_id)'
  OWNED_NOTE = 'EXISTS (SELECT 1 FROM clients WHERE clients.id = notes.notable_id ' \
               'AND clients.organization_id = notes.organization_id)'

  belongs_to :organization

  has_many :phones, -> { where(Client::OWNED_PHONE) }, as: :phoneable, dependent: :restrict_with_exception
  has_many :note_entries, -> { where(Client::OWNED_NOTE) },
           class_name: 'Note', as: :notable, inverse_of: :notable, dependent: :destroy
  accepts_nested_attributes_for :phones,
                                allow_destroy: true,
                                reject_if: ->(attrs) { attrs['number'].blank? && attrs['id'].blank? }
  belongs_to :sat_fiscal_regime, -> { with_deleted }, optional: true

  validates :code,
            presence: true,
            uniqueness: { scope: :organization_id, conditions: -> { where(deleted_at: nil) } },
            length: { maximum: 30 },
            format: { with: /\A[A-Za-z0-9\-_]+\z/, message: :invalid_format }

  validates :name, presence: true, length: { maximum: 150 }

  validates :email,
            length: { maximum: 150 },
            format: { with: URI::MailTo::EMAIL_REGEXP },
            allow_blank: true

  validates :rfc,
            length: { in: 12..13 },
            uniqueness: { scope: :organization_id, conditions: -> { where(deleted_at: nil) } },
            format: { with: /\A[A-Z&Ñ]{3,4}\d{6}[A-Z0-9]{3}\z/i, message: :invalid_format },
            allow_blank: true

  validates :postal_code,
            format: { with: /\A\d{5}\z/, message: :invalid_format },
            allow_blank: true

  validates :credit_limit, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_CREDIT_LIMIT }
  validate :credit_limit_precision
  validate :historical_contact_integrity, if: :persisted?
  validate :fiscal_regime_is_current, if: :fiscal_regime_requires_validation?
  validates :notes, length: { maximum: 1000 }, allow_blank: true

  enum :status, { active: 'active', inactive: 'inactive' }, validate: true, default: :active

  scope :not_deleted, -> { where(deleted_at: nil) }
  scope :for_organization, ->(organization) { organization ? where(organization_id: organization.id) : none }
  scope :available, -> { not_deleted.where(status: :active) }

  before_validation :normalize_fields

  private

  def credit_limit_precision
    value = BigDecimal(credit_limit_before_type_cast.to_s, exception: false)
    return unless value&.finite? && value != value.round(2)

    errors.add(:credit_limit, :invalid_precision)
  end

  def historical_contact_integrity
    errors.add(:notes, :ownership_conflict) if conflicting_historical_note?
    return unless phones.any? { |phone| phone.new_record? && !phone.marked_for_destruction? && phone.number.present? }

    conflicts = Phone.active.where(phoneable: self).where('organization_id IS DISTINCT FROM ?', organization_id)
    return unless conflicts.exists?

    errors.add(:base, :phone_ownership_conflict)
  end

  def conflicting_historical_note?
    return false unless note_field_assigned? && notes.present?

    Note.general.where(notable: self).where('organization_id IS DISTINCT FROM ?', organization_id).exists?
  end

  def fiscal_regime_requires_validation?
    sat_fiscal_regime_id.present? && (new_record? || will_save_change_to_sat_fiscal_regime_id?)
  end

  def fiscal_regime_is_current
    return if SatFiscalRegime.current.exists?(id: sat_fiscal_regime_id)

    errors.add(:sat_fiscal_regime_id, :invalid)
  end

  def normalize_fields
    normalize_contact_info
    normalize_identifiers
    normalize_optional_fields
  end

  def normalize_contact_info
    self.postal_code = postal_code.to_s.strip.presence
  end

  def normalize_identifiers
    self.code = code.to_s.strip
    self.name = name.to_s.strip
  end

  def normalize_optional_fields
    self.rfc = rfc.to_s.strip.upcase.presence
    self.email = email.to_s.strip.downcase.presence
  end
end
