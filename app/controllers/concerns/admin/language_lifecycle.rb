# frozen_string_literal: true

module Admin
  module LanguageLifecycle
    extend ActiveSupport::Concern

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

    private

    def lifecycle_response(action)
      notify_language(current_user, @language, 'updated')
      redirect_to admin_language_path(@language),
                  notice: t("admin.languages.ui.lifecycle.#{action}"), status: :see_other
    end
  end
end
