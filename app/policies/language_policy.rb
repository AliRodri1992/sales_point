# frozen_string_literal: true

class LanguagePolicy < CatalogPolicy
  self.permission_prefix = 'languages'

  def activate? = update?
  def deactivate? = update?
end
