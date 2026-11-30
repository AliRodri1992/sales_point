# frozen_string_literal: true

class TranslationBackup < ApplicationRecord
  belongs_to :language
  belongs_to :requested_by, class_name: 'User', optional: true

  enum :kind, { sync: 'sync', import: 'import' }, validate: true
  enum :status, { queued: 'queued', running: 'running', completed: 'completed', failed: 'failed' }, validate: true

  scope :pending, -> { where(status: %w[queued running]) }

  def downloadable?
    completed? && yaml_content.present? && Digest::SHA256.hexdigest(yaml_content) == checksum
  end
end
