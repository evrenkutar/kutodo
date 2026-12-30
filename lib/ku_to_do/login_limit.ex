defmodule KuToDo.LoginLimit do
  @moduledoc "Single-instance sign-in budget shared by web and mobile, before Argon2."
  use GenServer

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  def allow?(username), do: GenServer.call(__MODULE__, {:attempt, username})

  @impl true
  def init(_) do
    :timer.send_interval(60_000, :reset)
    {:ok, {0, %{}}}
  end

  @impl true
  def handle_info(:reset, _state), do: {:noreply, {0, %{}}}

  @impl true
  def handle_call({:attempt, username}, _from, {total, counts} = state) do
    attempts = Map.get(counts, username, 0)

    if total < 120 and attempts < 12 do
      {:reply, true, {total + 1, Map.put(counts, username, attempts + 1)}}
    else
      {:reply, false, state}
    end
  end
end
