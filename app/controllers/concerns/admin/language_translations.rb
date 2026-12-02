# frozen_string_literal: true

module Admin
  module LanguageTranslations
    extend ActiveSupport::Concern

    def translations
      directory = TranslationBackups::Directory.new(@language)
      @translation_counts = directory.counts
      @unfiltered_count = directory.rows.size
      @source_available = directory.source.any?
      @pending_backup = @language.translation_backups.pending.first
      @translation_rows = paginate_translation_rows(filtered_translations(directory), 'translations')
    rescue TranslationBackups::Catalog::InvalidSource
      redirect_to admin_language_path(@language), alert: t('admin.translation_manager.invalid_source')
    end

    def sync_translations
      backup = @language.translation_backups.create!(kind: :sync, requested_by: current_user)
      job = TranslationBackupJob.perform_later(backup.id)
      raise ActiveJob::EnqueueError unless job

      translation_redirect(:queued)
    rescue ActiveRecord::RecordNotUnique
      translation_redirect(:already_running, :alert)
    rescue ActiveJob::EnqueueError
      backup&.update!(status: :failed, error_code: 'enqueue_failed', finished_at: Time.current)
      translation_redirect(:sync_failed, :alert)
    end

    def import_translations
      yaml = TranslationBackups::ImportCandidate.new(@language, params[:yaml_file]).call
      @language.translation_backups.create!(kind: :import, status: :completed, requested_by: current_user,
                                            yaml_content: yaml, checksum: Digest::SHA256.hexdigest(yaml),
                                            finished_at: Time.current)
      translation_redirect(:imported)
    rescue TranslationBackups::Catalog::InvalidSource
      translation_redirect(:invalid_import, :alert)
    end

    def export_translations
      catalog = TranslationBackups::Catalog.new(@language.code)
      raise TranslationBackups::Catalog::InvalidSource if catalog.entries.empty?

      download_translation_yaml(catalog.yaml, "translations-#{@language.code}.yml")
    rescue TranslationBackups::Catalog::InvalidSource
      translation_redirect(:invalid_source, :alert)
    end

    def translation_backups
      scope = @language.translation_backups.select(
        :id, :language_id, :requested_by_id, :kind, :status, :counts, :created_at
      ).includes(:requested_by).order(created_at: :desc, id: :desc)
      @backups = paginate_translation_rows(scope, 'translation_backups')
    end

    def restore_translation_backup
      backup = @language.translation_backups.find(params[:backup_id])
      return head :unprocessable_content unless backup.downloadable?

      download_translation_yaml(backup.yaml_content, "translations-#{@language.code}-#{backup.id}-review.yml")
    end

    private

    def filtered_translations(directory)
      directory.filtered(search: params[:search], status: params[:status], prefix: params[:prefix],
                         sort: params[:sort], direction: params[:direction])
    end

    def translation_redirect(message, level = :notice)
      redirect_to translations_admin_language_path(@language), status: :see_other,
                                                               **{ level => t("admin.translation_manager.#{message}") }
    end

    def paginate_translation_rows(rows, key)
      @per_page = table_page_size_for(key)
      @total_count = rows.size
      @total_pages = [(@total_count.to_f / @per_page).ceil, 1].max
      @current_page = params[:page].to_i.clamp(1, @total_pages)
      offset = (@current_page - 1) * @per_page
      rows.is_a?(Array) ? rows.slice(offset, @per_page) : rows.offset(offset).limit(@per_page)
    end

    def download_translation_yaml(yaml, filename)
      send_data yaml, filename:, type: 'application/x-yaml', disposition: 'attachment'
    end
  end
end
