class ApplicationMailer < ActionMailer::Base
  # Production must never send mail from a placeholder address.
  sender = if Rails.env.production?
             ENV.fetch('DELTA_POS_MAIL_FROM')
           else
             ENV.fetch('DELTA_POS_MAIL_FROM', 'from@example.com')
           end
  if Rails.env.production? && (!sender.match?(URI::MailTo::EMAIL_REGEXP) ||
                               sender.end_with?('@example.com'))
    raise 'DELTA_POS_MAIL_FROM must be a valid, authorized production sender'
  end

  default from: sender
  layout 'mailer'

  # The logo travels with the message instead of depending on localhost.
  before_action :attach_platform_brand_logo

  private

  def attach_platform_brand_logo
    path = Rails.root.join('app/assets/images', EmailTemplates::Branding::PLATFORM_LOGO_EMAIL)
    attachments.inline[EmailTemplates::Branding::PLATFORM_LOGO_EMAIL] = {
      mime_type: 'image/png', content: path.binread
    }
    attachments[EmailTemplates::Branding::PLATFORM_LOGO_EMAIL]
      .content_id = '<delta-pos-email-logo@delta-pos>'
  end
end
