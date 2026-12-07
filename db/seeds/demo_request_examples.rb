# frozen_string_literal: true

module DemoRequestExamples
  COUNT = 18
  STATUSES = %w[pending contacted scheduled completed converted cancelled].freeze
  LOCALES = %w[es en ko].freeze
  COMPANIES = [
    'Mercado Aurora', 'Moda Horizonte', 'Cocina del Valle', 'Farmacia Brisa',
    'Abarrotes Nube', 'Boutique Prisma', 'Café Estación', 'Farmacia Lirio',
    'Mercado Roble', 'Moda Nómada', 'Bistró Olivo', 'Farmacia Ámbar',
    'Despensa Sol', 'Tienda Cobalto', 'Restaurante Cedro', 'Farmacia Coral',
    'Mercado Marea', 'Moda Arena'
  ].freeze

  class << self
    def seed!(assignees: [])
      return unless Rails.env.development? || Rails.env.test?

      now = Time.current
      eligible = assignees.select { |user| user.employee? && user.active? }
      COUNT.times do |index|
        email = format('delta-demo-request-%02d@example.invalid', index + 1)
        next if DemoRequest.with_deleted.exists?(email:)

        request = build_request(index, email, now, eligible)
        persist!(request)
      end
    end

    private

    def build_request(index, email, now, assignees)
      status = STATUSES.fetch(index / 3)
      request = DemoRequest.new(**identity_attributes(index, email, now), status:)
      request.assign_attributes(contact_attributes(index, now)) unless request.pending?
      request.assign_attributes(lifecycle_attributes(request, index, now))
      request.assigned_to = assignees[index % assignees.size] if !request.pending? && assignees.any? && index.odd?
      request
    end

    def identity_attributes(index, email, now)
      created_at = now - (30 + index).days
      {
        name: format('Prospecto Demo %02d', index + 1), email:,
        phone: format('+120255501%02d', index), company: "Demo · #{COMPANIES.fetch(index)}",
        business_type: DemoRequest::BUSINESS_TYPES.fetch(index % DemoRequest::BUSINESS_TYPES.size),
        branches: (index % 8) + 1, locale: LOCALES.fetch(index % LOCALES.size),
        message: 'Solicitud ficticia para pruebas del catálogo de Delta POS.',
        terms_accepted: true, terms_accepted_at: created_at, created_at:, updated_at: now
      }
    end

    def contact_attributes(index, now)
      {
        contacted_at: now - (10 + index).days,
        contact_channel: DemoRequest::CONTACT_CHANNELS.fetch(index % DemoRequest::CONTACT_CHANNELS.size),
        contact_outcome: DemoRequest::CONTACT_OUTCOMES.fetch(index % DemoRequest::CONTACT_OUTCOMES.size)
      }
    end

    def lifecycle_attributes(request, index, now)
      case request.status
      when 'contacted' then follow_up_attributes(index, now)
      when 'scheduled' then { scheduled_at: now + (index % 3 + 2).days }.merge(follow_up_attributes(index, now))
      when 'completed' then completed_attributes(index, now).merge(follow_up_attributes(index, now))
      when 'converted'
        completed_attributes(index, now).merge(converted_at: now - 1.day, demo_outcome: 'very_interested')
      else {}
      end
    end

    def completed_attributes(index, now)
      {
        scheduled_at: now - 3.days,
        demo_outcome: DemoRequest::DEMO_OUTCOMES.fetch(index % DemoRequest::DEMO_OUTCOMES.size)
      }
    end

    def follow_up_attributes(index, now)
      case index % 3
      when 0 then { next_follow_up_at: now - 1.day, next_action: 'Revisar propuesta pendiente' }
      when 1 then { next_follow_up_at: now + 1.day, next_action: 'Confirmar próximos pasos' }
      else {}
      end
    end

    def persist!(request)
      raise ActiveRecord::RecordInvalid, request unless request.valid?

      DemoRequest.transaction do
        # Validated explicitly above. Bypass creation callbacks only for synthetic seed records:
        # no Noticed events, outgoing mail or scheduled reminder jobs.
        attributes = request.attributes.except('id')
        result = DemoRequest.insert_all!([attributes], returning: %w[id]) # rubocop:disable Rails/SkipsModelValidations
        record = DemoRequest.find(result.rows.first.first)
        record.activities.create!(action: 'created', created_at: record.created_at, updated_at: record.created_at)
        record_history!(record)
      end
    end

    def record_history!(record)
      return if record.pending?

      record.activities.create!(action: 'contact_registered', user: record.assigned_to,
                                details: { channel: record.contact_channel, outcome: record.contact_outcome },
                                created_at: record.contacted_at, updated_at: record.contacted_at)
      record.activities.create!(action: 'status_changed', user: record.assigned_to,
                                details: { from: 'pending', to: record.status })
    end
  end
end
