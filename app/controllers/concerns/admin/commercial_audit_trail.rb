# frozen_string_literal: true

module Admin
  # Captures nested promotion changes independently of the commercial CRUD flow.
  module CommercialAuditTrail
    private

    def persist_with_audit?
      action = @record.new_record? ? 'create' : 'update'
      old_children = promotion_audit_snapshot if @record.is_a?(Promotion)
      return false unless persist_record

      fields = @record.saved_changes.keys - %w[id created_at updated_at organization_id]
      details = { fields: }
      details[:associations] = promotion_audit_changes(old_children, promotion_audit_snapshot) if old_children
      FinancialAuditEvent.record!(organization: current_organization, actor: current_user, details:,
                                  event: "#{resource_class.model_name.singular}.#{action}", subject: @record)
      true
    end

    def promotion_audit_snapshot
      {
        promotion_benefits: @record.promotion_benefits.reload.index_by(&:id).transform_values do |benefit|
          benefit.attributes.slice('kind', 'value')
        end,
        promotion_conditions: @record.promotion_conditions.reload.index_by(&:id).transform_values do |condition|
          condition.attributes.slice('kind', 'product_id', 'category_id', 'quantity', 'amount', 'customer_segment')
        end
      }
    end

    def promotion_audit_changes(before, after)
      before.to_h.each_with_object({}) do |(association, previous), changes|
        diff = promotion_association_diff(previous, after.fetch(association))
        changes[association] = diff if diff.values.any?(&:present?)
      end
    end

    def promotion_association_diff(previous, current)
      {
        created: current.keys - previous.keys,
        removed: previous.keys - current.keys,
        updated: updated_promotion_rows(previous, current)
      }
    end

    def updated_promotion_rows(previous, current)
      (previous.keys & current.keys).filter_map do |id|
        fields = changed_promotion_fields(previous.fetch(id), current.fetch(id))
        { id:, fields: } if fields.any?
      end
    end

    def changed_promotion_fields(previous, current)
      (previous.keys | current.keys).reject { |field| previous[field] == current[field] }
    end
  end
end
