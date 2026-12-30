defmodule KuToDoWeb.DueDate do
  use Hologram.Component

  prop :task, :map, required: true
  prop :today, :string, required: true
  prop :edit, :boolean, default: false
  prop :parent, :any, default: nil

  def template do
    ~HOLO"""
    {%if @edit}
      <div class="space-y-1">
        <div class="flex items-end gap-2">
          <label class="min-w-0 flex-1 text-sm font-semibold">
            Due date
            <input type="date" min="0001-01-01" max="9999-12-31" aria-label={"Due date for " <> @task.title} value={@task[:due_date] || ""} $change={action: :queue, target: "page", params: %{kind: "set_due_date", id: @task.id, parent: @parent}} />
          </label>
          {%if @task[:due_date]}
            <button type="button" class="link min-h-12" aria-label={"Clear due date for " <> @task.title} $click={action: :queue, target: "page", params: %{kind: "set_due_date", id: @task.id, parent: @parent, value: ""}}>Clear</button>
          {/if}
        </div>
        {%if overdue?(@task, @today)}<span class="text-sm font-semibold text-red-700">Overdue</span>{/if}
      </div>
    {%else}
      {%if overdue?(@task, @today)}
        <span class="text-sm font-semibold text-red-700">Overdue · <time datetime={@task[:due_date]}>{@task[:due_date]}</time></span>
      {%else}
        <span class="text-sm text-muted">Due <time datetime={@task[:due_date]}>{@task[:due_date]}</time></span>
      {/if}
    {/if}
    """
  end

  # Dates are zero-padded ISO days. Older cached rows may have no due_date key.
  def overdue?(task, today) do
    date = task[:due_date]
    not task.done and is_binary(date) and date != "" and date < today
  end
end
