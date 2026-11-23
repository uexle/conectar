# The first steps, each read from its real state. Of the environment: a table exists, one is
# published, a record was created, someone besides the first person has an account, an API token was
# issued. Of a project (`project:`): the first three, read in that project only. A step marks itself
# when it happens; the first one not done is the current one.
class Organizations::FirstSteps
  KEYS = %i[ table publish records person token ].freeze
  PROJECT_KEYS = %i[ table publish records ].freeze

  Step = Data.define(:key, :done)

  def initialize(project: nil)
    @project = project
  end

  def keys = @project ? PROJECT_KEYS : KEYS

  def steps
    @steps ||= keys.map { |key| Step.new(key:, done: public_send(:"#{key}?")) }
  end

  def done_count = steps.count(&:done)
  def complete? = steps.all?(&:done)
  def current = steps.find { |step| !step.done }

  def table? = models.exists?
  def publish? = models.live.exists?
  def records? = events.exists?(action: "record.created")
  def person? = Organizations::User.limit(2).count > 1
  def token? = Organizations::AuditEvent.exists?(action: "token.issued")

  private
  def models = @project ? Organizations::Model.catalog.where(project_id: @project.id) : Organizations::Model.catalog
  def events = @project ? Organizations::AuditEvent.where(project_id: @project.id) : Organizations::AuditEvent
end
