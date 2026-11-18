# The environment's first steps, each read from its real state: a table exists, one is published, a
# record was created, someone besides the first person has an account, an API token was issued. A
# step marks itself when it happens; the first one not done is the current one.
class Organizations::FirstSteps
  KEYS = %i[ table publish records person token ].freeze

  Step = Data.define(:key, :done)

  def steps
    @steps ||= KEYS.map { |key| Step.new(key:, done: public_send(:"#{key}?")) }
  end

  def done_count = steps.count(&:done)
  def complete? = steps.all?(&:done)
  def current = steps.find { |step| !step.done }

  def table? = Organizations::Model.catalog.exists?
  def publish? = Organizations::Model.catalog.live.exists?
  def records? = Organizations::AuditEvent.exists?(action: "record.created")
  def person? = Organizations::User.limit(2).count > 1
  def token? = Organizations::AuditEvent.exists?(action: "token.issued")
end
