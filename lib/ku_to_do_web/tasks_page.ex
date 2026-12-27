defmodule KuToDoWeb.TasksPage do
  use Hologram.Page

  alias KuToDo.{Accounts, Tasks}

  route "/"
  layout KuToDoWeb.Layout

  state :username, :string, default: ""
  state :registering, :boolean, default: false
  state :board, :map, default: %{}
  state :sidebar_open, :boolean, default: true
  state :drawer_open, :boolean, default: false
  state :settings, :string, default: "closed"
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
      {%if @username != ""}
        <button class="menu-toggle hidden md:grid" aria-controls="lists" aria-expanded={if(@sidebar_open, do: "true", else: "false")} aria-label="Toggle lists" title="Toggle lists" $click="toggle_sidebar">
          <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true">
            <rect x="3" y="4" width="18" height="16" rx="3" /><path d="M9 4v16" />
          </svg>
        </button>
        <button class="menu-toggle grid md:hidden" aria-controls="lists" aria-expanded={if(@drawer_open, do: "true", else: "false")} aria-label="Open lists" $click="open_drawer">
          <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
            <path d="M4 6h16M4 12h16M4 18h16" />
          </svg>
        </button>
      {/if}
      <img src="/favicon.svg" alt="" width="36" height="36" /> KuToDo
      {%if @username != ""}
        <span class="account">{@username}</span>
        <button class="link" $click={command: :logout}>Sign out</button>
      {/if}
    </header>
    {%if @username == ""}
      <main class="auth">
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
      </main>
    {%else}
      <div class="workspace">
        {%if @drawer_open}
          <button class="backdrop" tabindex="-1" aria-label="Dismiss lists" $click="close_drawer"></button>
        {/if}
        <aside id="lists" class="sidebar" data-sidebar={if(@sidebar_open, do: "open", else: "closed")} data-drawer={if(@drawer_open, do: "open", else: "closed")}>
          <div class="flex items-center justify-between">
            <h2 class="mt-0 px-2">Lists</h2>
            <button class="menu-toggle grid md:hidden" aria-label="Close lists" $click="close_drawer">
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
                <path d="M5 5l14 14M5 19L19 5" />
              </svg>
            </button>
          </div>
          <nav aria-label="Lists">
            {%for list <- @board.lists}
              <button aria-current={if(list.id == @board.active.id, do: "true", else: "false")} $click={command: :select, params: %{list_id: list.id}}>
                {%if list.icon != ""}<span aria-hidden="true">{list.icon}</span>{/if}
                <span class="min-w-0 flex-1">{list.name} <small>{if(list.shared, do: "Shared", else: "Private")}</small></span>
                {%if list.starred}<span class="favorite" aria-label="Starred">★</span>{/if}
              </button>
            {/for}
          </nav>
          <form class="new-list" $submit={command: :create_list}>
            <input name="name" placeholder="New list name" aria-label="New list name" required maxlength="60" value={@new_list} $change="name_list" />
            <button class="add" type="submit">+ New list</button>
          </form>
        </aside>
        <main aria-labelledby="heading">
          {%if @board.active}
            <div class="heading">
              <h1 id="heading">{%if @board.active.icon != ""}<span aria-hidden="true">{@board.active.icon} </span>{/if}{@board.active.name}</h1>
              <button class="star ml-auto" aria-label="Star list" aria-pressed={if(@board.active.starred, do: "true", else: "false")} title="Star list" $click={command: :star_list, params: %{list_id: @board.active.id}}>
                {if(@board.active.starred, do: "★", else: "☆")}
              </button>
              {%if @board.active.mine}
                <button class="menu-toggle grid" aria-label="List settings" title="List settings" aria-expanded={if(@settings == "closed", do: "false", else: "true")} $click="toggle_settings">
                  <svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" aria-hidden="true">
                    <path d="M10 2h4l.5 2.5 1.5.6 2.1-1.3 2.8 2.8-1.3 2.1.6 1.5L22 10.5v3l-2.5.5-.6 1.5 1.3 2.1-2.8 2.8-2.1-1.3-1.5.6L13.5 22h-3l-.5-2.5-1.5-.6-2.1 1.3-2.8-2.8 1.3-2.1-.6-1.5L2 13.5v-3l2.5-.5.6-1.5-1.3-2.1 2.8-2.8 2.1 1.3 1.5-.6Z" />
                    <circle cx="12" cy="12" r="3.5" />
                  </svg>
                </button>
              {/if}
            </div>
            <div class="access">
              <span role="status">{Enum.count(@board.tasks, fn task -> !task.done end)} open</span>
              <span>{if(@board.active.mine, do: if(@board.active.shared, do: "Shared", else: "Private"), else: "Shared by " <> @board.active.owner)}</span>
              <button class="link" $click={command: :select, params: %{list_id: @board.active.id}}>Refresh</button>
            </div>
            {%if @board.active.mine and @settings != "closed"}
              <section class="settings" aria-label="List settings">
                {%if @settings == "confirm"}
                  <p role="alert">Remove <strong>“{@board.active.name}”</strong>? This permanently deletes the list and all its tasks for everyone.</p>
                  <div class="flex flex-wrap justify-end gap-3">
                    <button class="link" $click="cancel_removal">Cancel</button>
                    <button class="danger" $click={command: :remove_list, params: %{list_id: @board.active.id, confirmed: true}}>Confirm removal</button>
                  </div>
                {%else}
                  <fieldset class="icons">
                    <legend>List icon</legend>
                    {%for {icon, label} <- Tasks.icons()}
                      <button aria-label={label} title={label} aria-pressed={if(icon == @board.active.icon, do: "true", else: "false")} $click={command: :icon, params: %{list_id: @board.active.id, icon: icon}}>
                        {if(icon == "", do: "∅", else: icon)}
                      </button>
                    {/for}
                  </fieldset>
                  <label for="list-name">Rename list</label>
                  <form $submit={command: :rename, params: %{list_id: @board.active.id}}>
                    <input id="list-name" name="name" required maxlength="60" value={@board.active.name} />
                    <button class="add" type="submit">Rename</button>
                  </form>
                  <label for="member">Share list</label>
                  <form $submit={command: :share, params: %{list_id: @board.active.id}}>
                    <input id="member" name="member" placeholder="Username" aria-label="Member username" required maxlength="32" value={@invite} $change="invite" />
                    <button class="add" type="submit">Share</button>
                  </form>
                  {%for member <- @board.members}
                    <p class="member">{member} <button class="link" $click={command: :revoke, params: %{list_id: @board.active.id, member: member}}>Remove access</button></p>
                  {/for}
                  <button class="link text-red-700" $click="ask_removal">Remove list</button>
                {/if}
              </section>
            {/if}
          {%else}
            <h1 id="heading">No lists yet</h1>
            <p class="mt-2 text-muted">Open the lists menu to create your first list.</p>
          {/if}
          {%if @error != ""}<p role="alert">{@error}</p>{/if}
          {%if @board.active}
            <form $submit={command: :add, params: %{list_id: @board.active.id}}>
              <input name="title" aria-label="New task" placeholder="What needs doing?" autocomplete="off" required maxlength="200" value={@draft} $change="edit" />
              <button class="add" type="submit">+ Add</button>
            </form>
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
                    {%if @board.active.shared}
                      <select aria-label={"Assign " <> task.title} $change={command: :assign, params: %{list_id: @board.active.id, id: task.id}}>
                        <option value="" selected={task.assignee == nil}>Unassigned</option>
                        {%for member <- @board.members}
                          <option value={member} selected={task.assignee == member}>{member}</option>
                        {/for}
                      </select>
                    {/if}
                    <button class="star" aria-label={"Star task " <> task.title} aria-pressed={if(task.starred, do: "true", else: "false")} title="Star task" $click={command: :star_task, params: %{list_id: @board.active.id, id: task.id}}>
                      {if(task.starred, do: "★", else: "☆")}
                    </button>
                    <button class="delete" aria-label={"Delete " <> task.title} $click={command: :delete, params: %{list_id: @board.active.id, id: task.id}}>
                      <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                        <path d="M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7m4-7v7" />
                      </svg>
                    </button>
                  </li>
                {/for}
              </ul>
            {/if}
          {/if}
        </main>
      </div>
    {/if}
    """
  end

  def action(:toggle_sidebar, _, component),
    do: put_state(component, sidebar_open: !component.state.sidebar_open)

  def action(:open_drawer, _, component), do: put_state(component, drawer_open: true)
  def action(:close_drawer, _, component), do: put_state(component, drawer_open: false)

  def action(:toggle_settings, _, component) do
    settings = if component.state.settings == "closed", do: "open", else: "closed"
    put_state(component, settings: settings, error: "")
  end

  def action(:ask_removal, _, component), do: put_state(component, settings: "confirm")
  def action(:cancel_removal, _, component), do: put_state(component, settings: "open")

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
      drawer_open: false,
      settings: params.settings,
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
    |> put_action(:display, username: "", board: %{}, error: "", settings: "closed")
  end

  def command(name, params, server) do
    case current_user(server) do
      nil ->
        command(:logout, %{}, server)

      user ->
        settings = if name in [:share, :revoke, :rename, :icon], do: "open", else: "closed"

        case perform(user.id, name, params) do
          {:ok, list_id} ->
            display(server, user, list_id, settings)

          {:error, message} ->
            display(server, user, get_session(server, :selected), settings, message)
        end
    end
  end

  defp current_user(server),
    do: Accounts.current_user(server.user_id, get_session(server, :token))

  defp display(server, user, list_id, settings \\ "closed", error \\ "") do
    board = Tasks.workspace(user.id, list_id)

    server
    |> put_session(:selected, board.active && board.active.id)
    |> put_action(:display,
      username: user.username,
      board: board,
      error: error,
      settings: settings
    )
  end

  defp perform(_, :select, %{list_id: id}), do: {:ok, id}
  defp perform(user, :create_list, %{event: %{"name" => name}}), do: Tasks.create_list(user, name)

  defp perform(user, :star_list, %{list_id: list}), do: Tasks.edit(user, list, :star_list)

  defp perform(user, :icon, %{list_id: list, icon: icon}),
    do: Tasks.edit(user, list, {:icon, icon})

  defp perform(user, :assign, %{list_id: list, id: id, event: %{value: username}}),
    do: Tasks.edit(user, list, {:assign, id, username})

  defp perform(user, :rename, %{list_id: list, event: %{"name" => name}}),
    do: Tasks.edit(user, list, {:rename, name})

  defp perform(user, :remove_list, %{list_id: list, confirmed: true}),
    do: Tasks.edit(user, list, :remove_list)

  defp perform(user, :add, %{list_id: list, event: %{"title" => title}}),
    do: Tasks.edit(user, list, {:add, title})

  defp perform(user, :share, %{list_id: list, event: %{"member" => name}}),
    do: Tasks.edit(user, list, {:share, name})

  defp perform(user, :revoke, %{list_id: list, member: name}),
    do: Tasks.edit(user, list, {:revoke, name})

  defp perform(user, op, %{list_id: list, id: id}) when op in [:toggle, :delete, :star_task],
    do: Tasks.edit(user, list, {op, id})

  defp perform(_, _, _), do: {:error, "Invalid request."}
end
