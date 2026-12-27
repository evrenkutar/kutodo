defmodule KuToDoWeb.TasksPage do
  use Hologram.Page

  alias KuToDo.{Accounts, Tasks}

  route "/"
  layout KuToDoWeb.Layout

  state :username, :string, default: ""
  state :registering, :boolean, default: false
  state :board, :map, default: %{}
  state :draft, :string, default: ""
  state :new_list, :string, default: ""
  state :invite, :string, default: ""
  state :error, :string, default: ""

  def init(_params, component, server) do
    case current_user(server) do
      nil ->
        component

      user ->
        put_state(component,
          username: user.username,
          board: Tasks.workspace(user.id, get_session(server, :selected))
        )
    end
  end

  def template do
    ~HOLO"""
    <header>
      <img src="/favicon.svg" alt="" width="36" height="36" /> KuToDo
      {%if @username != ""}
        <span class="account">{@username}</span>
        <button class="link" $click={command: :logout}>Sign out</button>
      {/if}
    </header>
    {%if @username == ""}
      <section class="auth">
        <h1>{if(@registering, do: "Create account", else: "Sign in")}</h1>
        <p>Keep personal lists private or share them with others.</p>
        <form method="post" $submit={command: :authenticate, params: %{register: @registering}}>
          <label>Username<input name="username" autocomplete="username" required minlength="3" maxlength="32" /></label>
          <label>Password<input name="password" type="password" autocomplete={if(@registering, do: "new-password", else: "current-password")} required minlength="12" maxlength="128" /></label>
          {%if @registering}<small>Use at least 12 characters for your password.</small>{/if}
          {%if @error != ""}<p role="alert">{@error}</p>{/if}
          <button class="add" type="submit">{if(@registering, do: "Create account", else: "Sign in")}</button>
        </form>
        <button class="link" $click="switch_mode">{if(@registering, do: "Back to sign in", else: "Create account")}</button>
      </section>
    {%else}
      <nav aria-label="Lists">
        {%for list <- @board.lists}
          <button class={if(list.id == @board.active.id, do: "selected", else: "")} $click={command: :select, params: %{list_id: list.id}}>
            {list.name} <small>{if(list.shared, do: "Shared", else: "Private")}</small>
          </button>
        {/for}
      </nav>
      <form class="new-list" $submit={command: :create_list}>
        <input name="name" placeholder="New list name" aria-label="New list name" required maxlength="60" value={@new_list} $change="name_list" />
        <button class="add" type="submit">+ New list</button>
      </form>
      <section aria-labelledby="heading">
        <div class="heading">
          <h1 id="heading">{@board.active.name}</h1>
          <span role="status">{Enum.count(@board.tasks, fn task -> !task.done end)} open</span>
        </div>
        <div class="access">
          {%if @board.active.mine}
            <details>
              <summary>{if(@board.active.shared, do: "Manage sharing", else: "Share list")}</summary>
              <form $submit={command: :share, params: %{list_id: @board.active.id}}>
                <input name="member" placeholder="Username" aria-label="Member username" required maxlength="32" value={@invite} $change="invite" />
                <button class="add" type="submit">Share</button>
              </form>
              {%for member <- @board.members}
                <p>{member} <button class="link" $click={command: :revoke, params: %{list_id: @board.active.id, member: member}}>Remove access</button></p>
              {/for}
            </details>
          {%else}
            <span>Shared by {@board.active.owner}</span>
          {/if}
          <button class="link" $click={command: :select, params: %{list_id: @board.active.id}}>Refresh</button>
        </div>
        <form $submit={command: :add, params: %{list_id: @board.active.id}}>
        <input name="title" aria-label="New task" placeholder="What needs doing?" autocomplete="off" required maxlength="200" value={@draft} $change="edit" />
        <button class="add" type="submit">+ Add</button>
      </form>
      {%if @error != ""}
        <p role="alert">{@error}</p>
      {/if}
      {%if @board.tasks == []}
        <div class="empty">
          <svg width="94" height="82" viewBox="0 0 94 82" fill="none" aria-hidden="true">
            <circle cx="47" cy="41" r="38" fill="#edf5dd" />
            <g stroke="#244d40" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">
              <rect x="25" y="16" width="44" height="53" rx="6" fill="#fff" />
              <path d="M37 11v10m20-10v10M35 35l3 3 5-6m6 3h10M35 51l3 3 5-6m6 3h10" />
              <path d="M77 24l6-4m-5 12h8M14 54l-5 4" />
            </g>
          </svg>
          <h2>Your list is empty</h2>
          <p>Add a task above to get started.</p>
        </div>
      {%else}
        <ul>
          {%for task <- @board.tasks}
            <li>
              <label>
                <input type="checkbox" checked={task.done} $change={command: :toggle, params: %{list_id: @board.active.id, id: task.id}} />
                <span>{task.title}</span>
              </label>
              <button class="delete" aria-label={"Delete " <> task.title} $click={command: :delete, params: %{list_id: @board.active.id, id: task.id}}>
                <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                  <path d="M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7m4-7v7" />
                </svg>
              </button>
            </li>
          {/for}
        </ul>
      {/if}
    </section>
    {/if}
    """
  end

  def action(:edit, params, component),
    do: put_state(component, draft: params.event.value, error: "")

  def action(:name_list, params, component),
    do: put_state(component, new_list: params.event.value, error: "")

  def action(:invite, params, component),
    do: put_state(component, invite: params.event.value, error: "")

  def action(:switch_mode, _, component),
    do: put_state(component, registering: !component.state.registering, error: "")

  def action(:failed, params, component), do: put_state(component, error: params.message)

  def action(:display, params, component) do
    put_state(component,
      username: params.username,
      board: params.board,
      registering: false,
      draft: "",
      new_list: "",
      invite: "",
      error: params.error
    )
  end

  def command(
        :authenticate,
        %{register: register, event: %{"username" => name, "password" => password}},
        server
      ) do
    result =
      if register, do: Accounts.register(name, password), else: Accounts.sign_in(name, password)

    case result do
      {:ok, id} ->
        Accounts.sign_out(get_session(server, :token))
        token = Accounts.start_session(id)

        server
        |> put_user_id(id)
        |> put_session(:token, token)
        |> display(Accounts.current_user(id, token), nil)

      {:error, message} ->
        put_action(server, :failed, message: message)
    end
  end

  def command(:logout, _, server) do
    Accounts.sign_out(get_session(server, :token))

    server
    |> delete_session(:token)
    |> delete_session(:selected)
    |> delete_user_id()
    |> put_action(:display, username: "", board: %{}, error: "")
  end

  def command(name, params, server) do
    case current_user(server) do
      nil ->
        command(:logout, %{}, server)

      user ->
        case perform(user.id, name, params) do
          {:ok, list_id} -> display(server, user, list_id)
          {:error, message} -> display(server, user, get_session(server, :selected), message)
        end
    end
  end

  defp current_user(server),
    do: Accounts.current_user(server.user_id, get_session(server, :token))

  defp display(server, user, list_id, error \\ "") do
    board = Tasks.workspace(user.id, list_id)

    server
    |> put_session(:selected, board.active.id)
    |> put_action(:display, username: user.username, board: board, error: error)
  end

  defp perform(_, :select, %{list_id: id}), do: {:ok, id}
  defp perform(user, :create_list, %{event: %{"name" => name}}), do: Tasks.create_list(user, name)

  defp perform(user, :add, %{list_id: list, event: %{"title" => title}}),
    do: Tasks.edit(user, list, {:add, title})

  defp perform(user, :share, %{list_id: list, event: %{"member" => name}}),
    do: Tasks.edit(user, list, {:share, name})

  defp perform(user, :revoke, %{list_id: list, member: name}),
    do: Tasks.edit(user, list, {:revoke, name})

  defp perform(user, op, %{list_id: list, id: id}) when op in [:toggle, :delete],
    do: Tasks.edit(user, list, {op, id})

  defp perform(_, _, _), do: {:error, "Invalid request."}
end
