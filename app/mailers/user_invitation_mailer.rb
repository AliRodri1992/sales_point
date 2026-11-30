# frozen_string_literal: true

require 'digest'

class UserInvitationMailer < ApplicationMailer
  after_deliver :mark_delivered
  rescue_from StandardError, with: :mark_delivery_failed

  def invite(invitation_id, encrypted_token)
    @invitation_id = invitation_id
    invitation = UserInvitation.includes(:user, :organization).find(invitation_id)
    raw_token = Users::InvitationDeliveryToken.decrypt(encrypted_token)
    return unless valid_invitation?(invitation, raw_token)

    @deliverable_invitation = invitation
    subject, html, plain = invitation_content(invitation, raw_token)
    send_invitation(invitation, subject:, html:, plain:)
  end

  private

  def invitation_content(invitation, raw_token)
    template = invitation_template(invitation)
    subject, html, plain = template.render_with(template_variables(invitation, raw_token))
    return [subject, html, plain] unless invitation.user.active?

    html, plain = Users::ExistingInvitationPresentation.call(
      html:, plain:, locale: template.locale, organization_name: invitation.organization.name
    )
    [subject, html, plain]
  end

  def send_invitation(invitation, subject:, html:, plain:)
    headers = EmailTemplates::Sender.headers_for(organization: invitation.organization)
    html = EmailTemplates::Branding.for_delivery(html)
    mail(to: invitation.user.email, subject:, **headers) do |format|
      format.html { render body: html, content_type: 'text/html' }
      format.text { render plain: }
    end
  end

  def mark_delivered
    @deliverable_invitation&.update!(delivery_status: 'sent', sent_at: Time.current)
  end

  def mark_delivery_failed(exception)
    invitation = UserInvitation.find_by(id: @invitation_id)
    invitation&.update!(delivery_status: 'failed')
    raise exception
  end

  def valid_invitation?(invitation, token)
    return false unless invitation.usable?

    ActiveSupport::SecurityUtils.secure_compare(invitation.token_digest, Digest::SHA256.hexdigest(token.to_s))
  end

  def invitation_template(invitation)
    EmailTemplate.ensure_invitation_template!
    locale = invitation.user.language&.code.presence || 'es'
    EmailTemplate.resolve(key: 'user_invitation', locale:, organization: invitation.organization) ||
      EmailTemplate.global.find_by!(key: 'user_invitation', locale: 'es', enabled: true)
  end

  def template_variables(invitation, token)
    EmailTemplates::Branding.values(organization: invitation.organization).merge(
      invited_name: invitation.user.display_name,
      recipient_name: invitation.user.display_name,
      recipient_email: invitation.user.email,
      organization_name: invitation.organization.name,
      activation_url: user_invitation_url(token:),
      expiration_hours: 72,
      current_year: Time.current.year
    )
  end
end
