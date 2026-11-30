# frozen_string_literal: true

class TranslationBackupJob < ApplicationJob
  queue_as :default

  def perform(backup_id)
    backup = TranslationBackup.find_by(id: backup_id)
    return unless backup && (backup.queued? || backup.running?)

    backup.with_lock { backup.update!(status: :running) if backup.queued? }
    notify(backup, 'backup_completed') if TranslationBackups::Synchronize.new(backup).call
  rescue StandardError => e
    fail_backup(backup)
    Rails.logger.error("Translation backup failed: #{e.class}: #{e.message}")
  end

  private

  def fail_backup(backup)
    return unless backup

    backup.with_lock do
      return if backup.completed?

      backup.update!(status: :failed, error_code: 'sync_failed', finished_at: Time.current)
    end
    notify(backup, 'backup_failed')
  end

  def notify(backup, action)
    user = backup.requested_by
    return unless user

    LanguageNotification.with(action:, record: backup.language, user:).deliver(user, enqueue_job: false)
    user.broadcast_notifications_refresh
  rescue StandardError => e
    Rails.logger.warn("Translation backup notification failed: #{e.class}")
  end
end
