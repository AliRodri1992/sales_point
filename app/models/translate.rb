# frozen_string_literal: true

class Translate < ApplicationRecord
  CACHE_REVISION_KEY = "delta-pos:i18n:#{Rails.env}:revision".freeze

  belongs_to :language, optional: true
  after_commit :invalidate_runtime_translations

  # Reading Redis once per backend check interval avoids SQL/Redis per I18n.t.
  def self.cache_revision
    Rails.cache.read(CACHE_REVISION_KEY).presence || @local_revision || 'initial'
  rescue StandardError => e
    Rails.logger.warn("Could not check I18n revision: #{e.class}: #{e.message}")
    @local_revision || 'initial'
  end

  def self.invalidate_cache_revision!
    @local_revision = SecureRandom.hex(16)
    Rails.cache.write(CACHE_REVISION_KEY, @local_revision)
  rescue StandardError => e
    Rails.logger.warn("Could not publish I18n revision: #{e.class}: #{e.message}")
  ensure
    backend = I18n.backend
    backends = backend.respond_to?(:backends) ? backend.backends : [backend]
    backends.each { |item| item.invalidate! if item.is_a?(I18n::Backend::DatabaseBackend) }
  end

  validates :key, presence: true, length: { maximum: 255 }
  validates :value, presence: true

  validates :language, presence: true, if: -> { ActiveRecord::Base.connection.column_exists?(:translates, :language_id) }

  validate :validate_uniqueness

  scope :by_language, ->(language) { where(language: language) if Translate.column_exists?(:language_id) }
  scope :by_locale, ->(locale) { by_locale_code(locale) }
  scope :by_key, ->(key) { where(key: key) }
  scope :by_locale_code, ->(code) { by_locale_code_query(code) }

  def self.by_locale_code_query(locale)
    if column_exists?(:language_id)
      joins(:language).where(languages: { code: locale })
    else
      where(locale: locale)
    end
  end

  def self.find_translation(key, locale)
    if column_exists?(:language_id)
      language = Language.find_by(code: locale)
      language && where(key: key, language: language).first
    else
      where(key: key, locale: locale).first
    end
  end

  def self.value_for(key, locale, default = nil)
    find_translation(key, locale)&.value || default
  end

  def self.load_from_file(file_path, locale_code, overwrite: false, dry_run: false)
    return unless File.exist?(file_path)

    content = YAML.safe_load_file(file_path)
    locale_hash = content[locale_code.to_s]

    return unless locale_hash

    language = Language.find_by(code: locale_code)
    return unless language

    options = { overwrite:, dry_run: }
    flatten_hash(locale_hash, '').each do |key, value|
      import_translation_entry(key, value, language, locale_code, options)
    end
  end

  def self.import_translation_entry(key, value, language, locale_code, options)
    return if options[:dry_run] || value.blank?

    lookup = column_exists?(:language_id) ? { key:, language: } : { key:, locale: locale_code }
    translation = find_or_initialize_by(**lookup)
    source = value.to_s

    changes = { yaml_value: source }
    changes[:value] = source if sync_yaml_translation?(translation, options)
    return if translation.persisted? && changes.all? { |field, value| translation.public_send(field) == value }

    translation.update!(changes)
  end
  private_class_method :import_translation_entry

  def self.sync_yaml_translation?(translation, options)
    translation.new_record? || options[:overwrite] ||
      (!translation.yaml_value.nil? && translation.value == translation.yaml_value)
  end
  private_class_method :sync_yaml_translation?
  def self.flatten_hash(hash, prefix = '')
    result = {}
    hash.each do |key, value|
      current_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
      if value.is_a?(Hash)
        result.merge!(flatten_hash(value, current_key))
      else
        result[current_key] = value
      end
    end
    result
  end

  def locale
    if self.class.column_exists?(:language_id)
      language && language[:code]
    else
      self[:locale]
    end
  end

  def self.column_exists?(column_name)
    ActiveRecord::Base.connection.column_exists?(:translates, column_name)
  end

  private

  def invalidate_runtime_translations
    self.class.invalidate_cache_revision!
  end

  def validate_uniqueness
    return unless translation_duplicates.exists?

    kind = self.class.column_exists?(:language_id) ? 'language' : 'locale'
    errors.add(:key, "already exists for this #{kind}")
  end

  def translation_duplicates
    relation = if self.class.column_exists?(:language_id)
                 Translate.where(key: key, language_id: language_id, deleted_at: nil)
               else
                 Translate.where(key: key, locale: self[:locale])
               end
    persisted? ? relation.where.not(id: id) : relation
  end
end
