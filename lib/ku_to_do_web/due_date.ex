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
        <div class="flex flex-wrap items-end gap-x-2">
          <label class="grid min-w-0 flex-[1_1_12rem] grid-cols-1 text-sm font-semibold">
            Due date
            <input type="date" min="0001-01-01" max="9999-12-31" aria-label={"Due date for " <> @task.title} value={@task[:due_date] || ""} $change={action: :queue, target: "page", params: %{kind: "set_due_date", id: @task.id, parent: @parent, time: @task[:due_time]}} />
          </label>
          {%if @task[:due_date]}
            <button type="button" class="link min-h-12" aria-label={"Clear due date for " <> @task.title} $click={action: :queue, target: "page", params: %{kind: "set_due_date", id: @task.id, parent: @parent, value: ""}}>Clear</button>
          {/if}
        </div>
        {%if @task[:due_date]}
          <div class="flex flex-wrap items-end gap-x-2">
            <label class="grid min-w-0 flex-[1_1_12rem] grid-cols-1 text-sm font-semibold">
              Time (optional)
              <input type="time" aria-label={"Due time for " <> @task.title} value={@task[:due_time] || ""} $change={action: :queue, target: "page", params: %{kind: "set_due_date", id: @task.id, parent: @parent, date: @task[:due_date]}} />
            </label>
            {%if @task[:due_time]}
              <button type="button" class="link min-h-12" aria-label={"Clear due time for " <> @task.title} $click={action: :queue, target: "page", params: %{kind: "set_due_date", id: @task.id, parent: @parent, value: @task[:due_date]}}>Clear time</button>
            {/if}
          </div>
        {/if}
        {%if overdue?(@task, @today)}<span class="text-sm font-semibold text-red-700">Overdue</span>{/if}
      </div>
    {%else}
      <span class={if(overdue?(@task, @today), do: "text-sm font-semibold text-red-700", else: "text-sm text-muted")}>
        {if(overdue?(@task, @today), do: "Overdue · ", else: "Due ")}<time datetime={combine(@task[:due_date], @task[:due_time])}>{@task[:due_date]}{%if @task[:due_time]} {@task[:due_time]}{/if}</time>
      </span>
    {/if}
    """
  end

  def combine("", _), do: ""
  def combine(date, time) when time in [nil, ""], do: date
  def combine(date, time), do: date <> "T" <> time

  def value(%{value: value}), do: value
  def value(%{date: date, event: event}), do: combine(date, event.value)
  def value(params), do: combine(params.event.value, params[:time])

  def overdue?(task, today) do
    date = task[:due_date]

    not task.done and is_binary(date) and date != "" and
      combine(date, task[:due_time] || "23:59") < today
  end
end
