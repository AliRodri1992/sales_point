# frozen_string_literal: true

module CatalogCodeAllocation
  extend ActiveSupport::Concern

  included do
    before_create :allocate_catalog_code, if: -> { code.blank? }
  end

  private

  # Allocate inside the insertion transaction. Form validation alone never reserves a number.
  def allocate_catalog_code
    Organization.lock.find(organization_id)
    prefix = self.class::CODE_PREFIX
    reserved = self.class.with_deleted.where(organization_id:).where('code ~ ?', "^#{prefix}-[0-9]+$")
    previous = reserved.maximum(Arel.sql("CAST(split_part(code, '-', 2) AS numeric)")).to_i
    self.code = "#{prefix}-#{format('%06d', previous + 1)}"
  end
end
