# frozen_string_literal: true

# Database overrides are optional; Rails' existing YAML backend remains the fallback.
# No database connection is made while configuring I18n, so db:migrate can bootstrap.
require 'i18n/backend/chain'

module I18n
  module Backend
    class DatabaseBackend < Simple
      REVISION_CHECK_INTERVAL = 10

      def initialize
        super
        @reload_mutex = Mutex.new
        @translations_loaded = false
        @translations = {}
        @initialized = true
        @next_check_at = 0.0
      end

      def lookup(locale, key, scope = [], options = {})
        refresh_translations
        super
      end

      # Called after a committed translation/language change in this process.
      # Other web/worker processes detect the shared revision within the interval.
      def invalidate!
        @reload_mutex.synchronize { @next_check_at = 0.0 }
      end

      private

      def refresh_translations
        return if monotonic_time < @next_check_at

        @reload_mutex.synchronize do
          now = monotonic_time
          return if now < @next_check_at

          # Throttle both revision checks and retries while the database is unavailable.
          @next_check_at = now + REVISION_CHECK_INTERVAL
          return unless translation_tables_exist?

          revision = Translate.cache_revision
          return if @translations_loaded && @loaded_revision == revision

          fresh = build_snapshot
          # Readers only see a complete snapshot; a failed load preserves the last one.
          @translations = fresh
          @initialized = true
          @translations_loaded = true
          @loaded_revision = revision
        end
      rescue StandardError => e
        Rails.logger.warn("Failed to refresh database translations: #{e.class}: #{e.message}")
      end

      def build_snapshot
        snapshot = {}
        Translate.includes(:language).find_each do |entry|
          locale = entry.language&.code
          next if locale.blank? || entry.key.blank?

          parts = entry.key.split('.')
          node = (snapshot[locale.to_sym] ||= {})
          parts[0..-2].each { |part| node = (node[part.to_sym] ||= {}) }
          node[parts.last.to_sym] = entry.value
        end
        snapshot
      end

      def translation_tables_exist?
        connection = ActiveRecord::Base.connection
        connection.data_source_exists?('translates') &&
          connection.data_source_exists?('languages') &&
          connection.column_exists?(:translates, :language_id)
      end

      def monotonic_time
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
    end
  end
end

begin
  # Keep the Rails-configured backend, including every configured locale file.
  fallback = I18n.backend
  unless fallback.is_a?(I18n::Backend::Chain) &&
         fallback.backends.any? { |backend| backend.is_a?(I18n::Backend::DatabaseBackend) }
    I18n.backend = I18n::Backend::Chain.new(I18n::Backend::DatabaseBackend.new, fallback)
  end
  Rails.logger.debug('Using I18n database overrides with YAML fallback')
rescue StandardError => e
  Rails.logger.warn("Failed to configure I18n database backend: #{e.class}: #{e.message}")
end
