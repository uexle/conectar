class Organizations::PublishModelJob < ApplicationJob
  def perform(model)
    model.apply_publication!
  end
end
