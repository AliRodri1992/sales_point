# frozen_string_literal: true

class LanguagePolicy < CatalogPolicy
  self.permission_prefix = 'languages'

  def activate? = update?
  def deactivate? = update?
  def translations? = permitted_action?('translations.view')
  def sync_translations? = translations? && permitted_action?('translations.sync')
  def import_translations? = translations? && permitted_action?('translations.import')
  def export_translations? = translations? && permitted_action?('translations.export')
  def translation_backups? = translations? && permitted_action?('translations.history')
  def restore_translation_backup? = translation_backups? && permitted_action?('translations.restore')
end
