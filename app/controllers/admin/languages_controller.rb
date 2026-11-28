# frozen_string_literal: true

module Admin
  class LanguagesController < ApplicationController
    include Admin::LanguagesListing

    layout 'admin_dashboard'
    before_action :authenticate_user!
    include CatalogAuthorization
    include CatalogNavigation

    before_action :set_language, only: %i[show edit update destroy activate deactivate]

    PER_PAGE = 10
    PER_PAGE_OPTIONS = TablePagePreference::OPTIONS

    SORTABLE_COLUMNS = %w[name code status created_at updated_at].freeze

    def index
      load_languages
    end

    def show; end

    def new
      @language = Language.new
    end

    def edit; end

    def create
      @language = Language.new(language_params)
      # A default locale created during initial setup must remain active.
      @language.status = @language.code == I18n.default_locale.to_s ? :active : :inactive

      if persist_new_language
        load_languages
        notify_language(current_user, @language, 'created')
        return if redirect_without_catalog_listing(@language, :created)

        respond_to do |format|
          format.turbo_stream { @swal_message = t('admin.languages.created') }
          format.html do
            redirect_to admin_languages_path(request.query_parameters), notice: t('admin.languages.created')
          end
        end
      else
        render :new, formats: :html, status: :unprocessable_content
      end
    end

    def update
      if @language.update(language_params)
        load_languages
        notify_language(current_user, @language, 'updated')
        return if redirect_without_catalog_listing(@language, :updated)

        respond_to do |format|
          format.turbo_stream { @swal_message = t('admin.languages.updated') }
          format.html do
            redirect_to admin_languages_path(request.query_parameters), notice: t('admin.languages.updated')
          end
        end
      else
        render :edit, formats: :html, status: :unprocessable_content
      end
    end

    def activate
      return lifecycle_response(:activated) if @language.active?

      unless @language.activate_if_ready
        return redirect_to admin_language_path(@language),
                           alert: @language.errors.full_messages.to_sentence, status: :see_other
      end

      lifecycle_response(:activated)
    end

    def deactivate
      return lifecycle_response(:deactivated) if @language.inactive?

      unless @language.deactivate_and_reassign_users
        return redirect_to admin_language_path(@language),
                           alert: @language.errors.full_messages.to_sentence, status: :see_other
      end

      lifecycle_response(:deactivated)
    end

    def destroy
      return redirect_destroy_failure unless @language.update(deleted_at: Time.current)

      load_languages
      notify_language(current_user, @language, 'destroyed')
      return if redirect_without_catalog_listing(@language, :destroyed)

      respond_to do |format|
        format.turbo_stream { @swal_message = t('admin.languages.destroyed') }
        format.html do
          redirect_to admin_languages_path(request.query_parameters), notice: t('admin.languages.destroyed')
        end
      end
    end

    def content
      current = helpers.current_language
      render partial: 'admin/shared/language_selector_content', locals: { current: }
    end

    private

    def set_language
      @language = Language.not_deleted.find(params[:id])
    end

    def redirect_destroy_failure
      redirect_to admin_languages_path(request.query_parameters),
                  alert: @language.errors.full_messages.to_sentence,
                  status: :see_other
    end

    def language_params
      # Status is intentionally not mass assignable through ordinary create/edit forms.
      params.expect(language: %i[name code flag_iso])
    end

    def lifecycle_response(action)
      notify_language(current_user, @language, 'updated')
      redirect_to admin_language_path(@language),
                  notice: t("admin.languages.ui.lifecycle.#{action}"), status: :see_other
    end

    def persist_new_language
      return false unless @language.valid?

      restored = Language.restore_retired(@language)
      return @language.save if restored.nil?
      return false unless restored

      @language = restored
      true
    end

    def notify_language(user, language, action)
      LanguageNotification
        .with(action: action, record: language, user: user)
        .deliver(user, enqueue_job: false)

      user.broadcast_notifications_refresh
      broadcast_language_selector
    end

    def broadcast_language_selector
      current = helpers.current_language
      html = render_to_string(
        partial: 'admin/shared/language_selector_content',
        formats: [:html],
        locals: { current: }
      )
      Turbo::StreamsChannel.broadcast_update_to(
        'language_selector',
        target: 'language_selector_content',
        html: html
      )
    end
  end
end
