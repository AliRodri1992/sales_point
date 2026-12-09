# frozen_string_literal: true

module DemoRequests
  class Submission
    IDENTITY_FIELDS = %w[name email phone company business_type branches message].freeze

    def initialize(request)
      @request = request
    end

    def save
      return false unless @request.valid?

      DemoRequest.transaction do
        lock_identity
        @duplicate = DemoRequest.where(identity).exists?(created_at: 10.minutes.ago..)
        @duplicate || @request.save
      end
    end

    def duplicate?
      @duplicate == true
    end

    private

    def identity
      @request.attributes.slice(*IDENTITY_FIELDS)
    end

    def lock_identity
      key = Digest::SHA256.hexdigest(identity.to_json).first(15).to_i(16)
      sql = DemoRequest.sanitize_sql_array(['SELECT pg_advisory_xact_lock(?)', key])
      DemoRequest.connection.select_value(sql)
    end
  end
end
