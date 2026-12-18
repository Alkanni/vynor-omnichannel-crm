# Runs a block in a thread of its own while the caller goes on, so two waits on the network overlap, such as the knowledge
# search of a reply and its scope check (see AiAgents::ReplyGenerator). The block adds its steps to the caller's request
# log run (see AiAgents::RequestRecorder) and uses a database connection of its own, back in the pool when the block ends;
# the pools leave room for one per job or request (see config/database.yml). The thread runs outside the Rails executor:
# in development, a reload waiting for the caller would keep it from starting while the caller waits for it, and the
# caller's own executor run already keeps the code loaded until both end.
class AiAgents::ParallelTask
  def initialize(&)
    recorder = AiAgents::RequestRecorder.current
    @thread = Thread.new do
      AiAgents::RequestRecorder.with_current(recorder) do
        # Returns the connection also when the block leased it for longer.
        { value: ActiveRecord::Base.with_connection(prevent_permanent_checkout: true, &) }
      end
    rescue StandardError => e
      { error: e }
    end
  end

  # Waits for the block to end, without raising what it raised. A caller that does not need what the block returned still
  # waits for it before it ends itself, so the task never outlives the caller.
  def wait = @thread.join

  # What the block of the task returned, after waiting for it; an error it raised is raised here.
  def value
    result = @thread.value
    raise result[:error] if result.key?(:error)

    result[:value]
  end
end
