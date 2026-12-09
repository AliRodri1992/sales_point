# frozen_string_literal: true

module Admin
  class ClientsController < ApplicationController
    layout 'admin_dashboard'
    before_action :authenticate_user!
    include CatalogAuthorization
    include CatalogNavigation
    include Admin::ClientsListing

    before_action :require_organization
    before_action :set_client, only: %i[show edit update destroy]

    PER_PAGE = 10
    PER_PAGE_OPTIONS = TablePagePreference::OPTIONS

    def index
      load_clients
      load_filter_fiscal_regimes
    end

    def show; end

    def new
      @client = current_organization.clients.new
      load_fiscal_regimes
    end

    def edit
      load_fiscal_regimes
    end

    def create
      @client = current_organization.clients.new(client_params)
      assign_phone_organization(@client)

      if @client.save
        notify_client(current_user, @client, 'created')
        return if redirect_without_catalog_listing(@client, :created)

        redirect_to admin_clients_path, flash: { swal_message: t('admin.clients.created') }
      else
        load_fiscal_regimes
        render :new, status: :unprocessable_content
      end
    rescue ActiveRecord::RecordNotUnique => e
      render_duplicate_error(:new, e)
    end

    def update
      @client.assign_attributes(client_params)
      assign_phone_organization(@client)
      if @client.save
        notify_client(current_user, @client, 'updated')
        return if redirect_without_catalog_listing(@client, :updated)

        redirect_to admin_clients_path, flash: { swal_message: t('admin.clients.updated') }
      else
        load_fiscal_regimes
        render :edit, status: :unprocessable_content
      end
    rescue ActiveRecord::RecordNotUnique => e
      render_duplicate_error(:edit, e)
    end

    def destroy
      @client.update!(deleted_at: Time.current)
      notify_client(current_user, @client, 'destroyed')
      return if redirect_without_catalog_listing(@client, :destroyed)

      respond_to do |format|
        format.turbo_stream do
          load_clients
          @swal_message = t('admin.clients.destroyed')
        end
        format.html do
          redirect_to admin_clients_path,
                      status: :see_other,
                      flash: { swal_message: t('admin.clients.destroyed') }
        end
      end
    end

    private

    def require_organization
      head :forbidden unless current_organization
    end

    def scoped_clients
      current_organization.clients.not_deleted
    end

    def set_client
      @client = scoped_clients.includes(:sat_fiscal_regime, :phones).find_by(id: params[:id])
      head :not_found unless @client
    end

    def load_filter_fiscal_regimes
      historical_ids = scoped_clients.where.not(sat_fiscal_regime_id: nil).select(:sat_fiscal_regime_id)
      @fiscal_regimes = SatFiscalRegime.with_deleted.where(id: SatFiscalRegime.current.select(:id))
                                     .or(SatFiscalRegime.with_deleted.where(id: historical_ids)).order(:code, :id).to_a
    end

    def load_fiscal_regimes
      @fiscal_regimes = SatFiscalRegime.current.order(:code).to_a
      selected = @client&.sat_fiscal_regime
      @fiscal_regimes.unshift(selected) if selected && @fiscal_regimes.exclude?(selected)
    end

    def client_params
      params.expect(
        client: [
          :code, :name, :email, :rfc, :sat_fiscal_regime_id, :postal_code,
          :credit_limit, :status, :notes,
          { phones_attributes: [%i[id number country_code kind label extension primary whatsapp_enabled _destroy]] }
        ]
      )
    end

    def assign_phone_organization(client)
      client.phones.each do |phone|
        phone.organization ||= current_organization
      end
    end

    def render_duplicate_error(template, error)
      @client.errors.add(duplicate_attribute(error), t('admin.clients.errors.duplicate'))
      load_fiscal_regimes
      render template, status: :unprocessable_content
    end

    def duplicate_attribute(error)
      result = error.cause.result if error.cause.respond_to?(:result)
      constraint = result&.error_field(PG::Result::PG_DIAG_CONSTRAINT_NAME)
      case constraint || error.message
      when /idx_clients_org_rfc_active|idx_clients_unassigned_rfc|index_clients_on_rfc/ then :rfc
      when /idx_clients_org_code_active|idx_clients_unassigned_code|index_clients_on_code/ then :code
      else
        raise error if error.cause

        :code
      end
    end

    def notify_client(user, client, action)
      ClientNotification
        .with(action: action, record: client, user:)
        .deliver(user, enqueue_job: false)

      user.broadcast_notifications_refresh
    end
  end
end
