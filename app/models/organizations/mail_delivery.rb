class Organizations::MailDelivery < Tenancy::Record
  include SentMailLog
end
