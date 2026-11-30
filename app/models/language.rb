# frozen_string_literal: true

class Language < ApplicationRecord
  has_many :users,
           dependent: :nullify
  has_many :translates,
           dependent: :destroy

  normalizes :code, with: ->(value) { value.strip.downcase }
  normalizes :flag_iso, with: ->(value) { value.strip.downcase }
  normalizes :name, with: ->(value) { value.strip }

  validates :code,
            presence: true,
            uniqueness: { case_sensitive: false, conditions: -> { where(deleted_at: nil) } },
            format: { with: /\A[a-z]{2}\z/, allow_blank: true },
            length: { maximum: 2 }

  validates :name,
            presence: true,
            length: { maximum: 100 }

  validate :supported_locale_if_active
  validate :code_is_immutable, on: :update
  validate :protect_default_locale

  validates :flag_iso,
            presence: true,
            length: { is: 2, allow_blank: true },
            format: { with: /\A[a-z]{2}\z/, allow_blank: true }

  enum :status,
       {
         active: 'active',
         inactive: 'inactive'
       },
       validate: true

  # Catalog languages start inactive until they pass the activation readiness check.
  ACTIVATION_KEYS = %w[admin.languages.index.title admin.languages.form.name admin.languages.statuses.active].freeze

  after_initialize :set_default_status, if: :new_record?
  after_commit :invalidate_translation_revision

  scope :available, lambda {
    where(status: :active, deleted_at: nil)
  }

  scope :selectable, -> { available.where(code: I18n.available_locales.map(&:to_s)) }

  scope :not_deleted, lambda {
    where(deleted_at: nil)
  }

  # Restore the archived row rather than creating another language ID.
  # Keeping the ID preserves its translations and references from other tables.
  def self.restore_retired(candidate)
    transaction do
      archived = only_deleted.where(code: candidate.code).order(:id).lock.first
      next unless archived

      archived.assign_attributes(name: candidate.name, flag_iso: candidate.flag_iso,
                                 status: candidate.status, deleted_at: nil)
      if archived.save
        archived
      else
        candidate.errors.merge!(archived.errors)
        false
      end
    end
  end

  # A configured locale must contain the minimum UI translations before it can be enabled.
  # This is a technical readiness check, not a full translation-coverage audit.
  def activation_blockers
    return [:unsupported_locale] unless I18n.available_locales.include?(code.to_s.to_sym)

    missing = ACTIVATION_KEYS.any? { |key| !I18n.exists?(key, code.to_sym, fallback: false) }
    missing ? [:missing_translations] : []
  end

  def activate_if_ready
    activation_blockers.each do |problem|
      errors.add(:base, I18n.t("admin.languages.ui.lifecycle.#{problem}"))
    end
    return false if errors.any?

    update!(status: :active)
    true
  rescue ActiveRecord::RecordInvalid
    false
  end

  # Keep user language preferences from pointing to a locale that is no longer selectable.
  def deactivate_and_reassign_users
    self.class.transaction do
      update!(status: :inactive)
      default = self.class.selectable.find_by(code: I18n.default_locale.to_s)
      # A bulk preference reassignment avoids triggering unrelated user lifecycle callbacks.
      # rubocop:disable-next Rails/SkipsModelValidations
      users.update_all(language_id: default&.id)
    end
    true
  rescue ActiveRecord::RecordInvalid
    false
  end

  def flag_url(_size = '64x48')
    path = "flags/#{flag_iso.to_s.downcase}.svg"
    path = 'flags/unknown.svg' unless Rails.root.join('app/assets/images', path).file?
    ActionController::Base.helpers.image_path(path)
  end

  def flag_srcset = "#{flag_url} 1x"

  private

  def invalidate_translation_revision
    Translate.invalidate_cache_revision!
  end

  def supported_locale_if_active
    return unless active? && code.present?
    return if I18n.available_locales.map(&:to_s).include?(code)

    errors.add(:code, I18n.t('admin.languages.validation.unsupported_locale'))
  end

  def code_is_immutable
    return unless will_save_change_to_code?

    errors.add(:code, I18n.t('admin.languages.validation.immutable_code'))
  end

  def protect_default_locale
    return unless code == I18n.default_locale.to_s
    return if active? && deleted_at.nil?

    errors.add(:base, I18n.t('admin.languages.validation.default_required'))
  end

  def set_default_status
    self.status ||= code == I18n.default_locale.to_s ? 'active' : 'inactive'
  end
end
