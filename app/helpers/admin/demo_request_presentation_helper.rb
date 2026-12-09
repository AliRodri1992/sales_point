# frozen_string_literal: true

module Admin
  module DemoRequestPresentationHelper
    STATUS_COLORS = {
      'pending' => 'bg-sky-50 text-sky-800',
      'contacted' => 'bg-blue-50 text-blue-800',
      'scheduled' => 'bg-violet-50 text-violet-800',
      'completed' => 'bg-teal-50 text-teal-800',
      'converted' => 'bg-emerald-50 text-emerald-800',
      'cancelled' => 'bg-rose-50 text-rose-800'
    }.freeze

    def demo_status_badge(status)
      color = STATUS_COLORS.fetch(status, 'bg-slate-100 text-slate-700')
      tag.span(t("admin.demo_requests.statuses.#{status}"),
               class: "inline-flex rounded-full px-2.5 py-1 text-xs font-semibold #{color}")
    end

    def demo_follow_up_label(record)
      return '—' if record.next_follow_up_at.blank? || record.converted? || record.cancelled?

      label = l(record.next_follow_up_at, format: :short)
      return label unless record.follow_up_due?

      tag.span("#{t('admin.demo_requests.metrics.overdue_title')}: #{label}", class: 'font-semibold text-rose-700')
    end

    def demo_field_required?(record, attribute)
      case attribute
      when :status then true
      when :scheduled_at then record.scheduled?
      when :contact_channel, :contact_outcome then record.contacted? || record.contacted_at.present?
      when :next_action then record.next_follow_up_at.present?
      when :next_follow_up_at then record.next_action.present?
      else false
      end
    end

  end
end
