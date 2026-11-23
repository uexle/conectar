class EnqueueReferenceDemoSeed < ActiveRecord::Migration[8.1]
  def up
    return unless Rails.env.production?

    # The outgoing container can still consume the queue while db:prepare runs on the new one.
    enqueued = ActiveJob::Base.logger.silence(Logger::FATAL) do
      Platform::ReferenceDemoSeedJob.set(wait: 2.minutes).perform_later
    end
    warn_enqueue_failure unless enqueued
  rescue StandardError
    warn_enqueue_failure
  end

  def down
  end

  private

  def warn_enqueue_failure
    Rails.logger.warn("[reference_demo] Could not enqueue the demo seed")
  end
end
