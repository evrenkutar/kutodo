defmodule KuToDoWeb.TasksPage do
  use Hologram.Page

  use Hologram.JS

  alias KuToDo.{Accounts, MicrosoftToDo, ProfilePictures, Tasks}
  alias KuToDoWeb.Avatar

  route "/"
  layout KuToDoWeb.Layout

  @no_task %{id: 0, title: "", assignee: nil}
  state :username, :string, default: ""
  state :picture, :string, default: ""
  state :assigning, :map, default: @no_task
  state :board, :map, default: %{}
  state :sidebar_open, :boolean, default: true
  state :drawer_open, :boolean, default: false
  state :settings, :string, default: "closed"
  state :draft, :string, default: ""
  state :adding_to, :integer, default: 0
  state :removing, :integer, default: 0
  state :hidden_done, :map, default: %{}
  state :new_list, :string, default: ""
  state :invite, :string, default: ""
  state :error, :string, default: ""
  state :notice, :string, default: ""

  def init(_params, component, server) do
    case current_user(server) do
      nil ->
        component

      user ->
        put_state(component,
          username: user.username,
          picture: user.picture,
          board: load_board(user.id, get_session(server, :selected))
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
        <button class="account" aria-label="Edit profile picture" title={"Edit profile picture: " <> @username} aria-haspopup="dialog" $click="edit_profile">
          <Avatar username={@username} picture={@picture} />
          <span class="hidden truncate sm:inline">{@username}</span>
        </button>
        <button class="link" $click={command: :logout}>Sign out</button>
      {/if}
    </header>
    {%if @username == ""}
      <main class="auth">
        <h1>Sign in</h1>
        <p>Keep personal lists private or share them with others.</p>
        <form method="post" $submit={command: :authenticate}>
          <label>Username<input name="username" autocomplete="username" required minlength="3" maxlength="32" /></label>
          <label>Password<input name="password" type="password" autocomplete="current-password" required minlength="12" maxlength="128" /></label>
          {%if @error != ""}<p role="alert">{@error}</p>{/if}
          <button class="add" type="submit">Sign in</button>
        </form>
      </main>
    {%else}
      <dialog id="import-lists" $ref="import_lists" aria-labelledby="import-heading">
        <h2 id="import-heading">Import from Microsoft To Do</h2>
        <p class="mt-2 text-sm text-muted">Import open and completed tasks into private lists. Checklist steps become subtasks. Reimport the same files to group previously imported steps. Duplicate titles are skipped within each list or parent task.</p>
        <form method="post" $submit={command: :import_lists}>
          <label for="exports" class="font-semibold">Choose JSON files</label>
          <input id="exports" type="file" accept=".json,application/json" multiple required />
          <small>One list per file. Up to 50 files, 5 MB total.</small>
          <p aria-live="polite" class="max-h-28 overflow-y-auto text-sm wrap-anywhere"></p>
          <input type="hidden" name="export_data" />
          <p role="alert" class="wrap-anywhere" hidden></p>
          <button class="add disabled:opacity-50" type="submit" disabled>Import</button>
        </form>
        <button class="link mt-3" $click="close_dialog">Cancel</button>
      </dialog>
      <dialog id="profile" $ref="profile" aria-labelledby="profile-heading">
        <h2 id="profile-heading">Profile picture</h2>
        <form method="post" $submit={command: :save_picture}>
          <div class="preview">
            <Avatar username={@username} picture={@picture} />
            <canvas hidden width="96" height="96" aria-label="Picture preview"></canvas>
          </div>
          <strong class="text-center wrap-anywhere">{@username}</strong>
          <label for="photo">Choose a picture</label>
          <input id="photo" type="file" accept="image/jpeg,image/png,image/webp" required aria-describedby="formats" />
          <small id="formats">JPEG, PNG or WebP up to 10 MB. People on lists shared with you can see your picture.</small>
          <input type="hidden" name="pixels" />
          <p role="alert" hidden></p>
          <button class="add disabled:opacity-50" type="submit" disabled>Save picture</button>
        </form>
        <div class="mt-2 flex justify-between">
          <button class="link" $click="close_dialog">Cancel</button>
          {%if @picture != ""}<button class="link text-red-700" $click={command: :remove_picture}>Remove picture</button>{/if}
        </div>
      </dialog>
      {%if @board.active && @board.active.shared}
        <dialog $ref="assignment" aria-labelledby="assign-heading" aria-describedby="assign-title">
          <h2 id="assign-heading">Assign task</h2>
          <p id="assign-title" class="mb-4 text-muted wrap-anywhere">{@assigning.title}</p>
          {%for member <- @board.members}
            <button class="choice" aria-pressed={if(@assigning.assignee == member, do: "true", else: "false")} $click={command: :assign, params: %{list_id: @board.active.id, id: @assigning.id, member: member}}>
              <Avatar username={member} picture={Map.get(@board.pictures, member)} />
              {member}
              {%if @assigning.assignee == member}<span aria-hidden="true" class="ml-auto">✓</span>{/if}
            </button>
          {/for}
          {%if @assigning.assignee}
            <button class="choice text-muted" $click={command: :assign, params: %{list_id: @board.active.id, id: @assigning.id, member: ""}}>Unassign</button>
          {/if}
          <button class="link mt-3" $click="close_dialog">Cancel</button>
        </dialog>
      {/if}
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
              <div class="list-row">
                <button aria-current={if(list.id == @board.active.id, do: "true", else: "false")} $click={command: :select, params: %{list_id: list.id}}>
                  {%if list.icon != ""}<span aria-hidden="true">{list.icon}</span>{/if}
                  <span class="min-w-0 flex-1">{list.name} <small>{if(list.shared, do: "Shared", else: "Private")}</small></span>
                  {%if list.starred}<span class="favorite" aria-label="Starred">★</span>{/if}
                </button>
                <button class="pin" aria-label={"Pin list " <> list.name} aria-pressed={if(list.pinned, do: "true", else: "false")} title={if(list.pinned, do: "Unpin list", else: "Pin to top")} $click={command: :pin_list, params: %{list_id: list.id, pinned: !list.pinned}}>
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                    <path d="M14 3l7 7-2 2-1.5-.5-4 4 .5 3-1.5 1.5L4 11.5 5.5 10l3 .5 4-4L12 5zM8 16l-5 5" />
                  </svg>
                </button>
              </div>
            {/for}
          </nav>
          <form class="new-list" $submit={command: :create_list}>
            <input name="name" placeholder="New list name" aria-label="New list name" required maxlength="60" value={@new_list} $change="name_list" />
            <button class="add" type="submit">+ New list</button>
          </form>
          <button class="link" aria-haspopup="dialog" $click="open_import">Import lists</button>
        </aside>
        <main aria-labelledby="heading">
          {%if @notice != ""}<p class="mb-4 rounded-xl bg-mint px-4 py-3 text-sm text-pine" aria-live="polite">{@notice}</p>{/if}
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
              <span role="status">{@board.open_count} open</span>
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
                  {%if @settings == "cleanup"}
                    <p role="alert">Permanently delete all completed tasks and subtasks in <strong>“{@board.active.name}”</strong> for everyone? Open subtasks of deleted tasks will become top-level tasks.</p>
                    <div class="flex flex-wrap justify-end gap-3">
                      <button class="link" $click="cancel_removal">Cancel</button>
                      <button class="danger" $click={command: :clear_completed, params: %{list_id: @board.active.id, confirmed: true}}>Delete completed items</button>
                    </div>
                  {%else}
                    <div class="flex flex-wrap justify-between gap-3">
                      <button class="link" $click="ask_cleanup">Clean up completed items</button>
                      <button class="link text-red-700" $click="ask_removal">Remove list</button>
                    </div>
                  {/if}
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
              {%for {done, tasks} <- @board.tasks}
                {%if done and tasks != []}
                  <button class="completed" aria-expanded={if(@hidden_done[0], do: "false", else: "true")} $click={:toggle_completed, id: 0}>
                    <span aria-hidden="true">›</span> Completed ({length(tasks)})
                  </button>
                {/if}
                {%if tasks != [] and !(done and @hidden_done[0])}
                  <ul class="tasks">
                    {%for task <- tasks}
                      <li>
                        <div class="task-row">
                          <label>
                            <input type="checkbox" checked={task.done} $change={command: :toggle, params: %{list_id: @board.active.id, id: task.id}} />
                            <span>{task.title}</span>
                          </label>
                          <button class="add-step" title="Add subtask" aria-label={"Add subtask to " <> task.title} aria-expanded={if(@adding_to == task.id, do: "true", else: "false")} $click={:add_step, id: task.id}>
                            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true">
                              <path d="M4 4v9a2 2 0 0 0 2 2h4m6-5v10m-5-5h10" />
                            </svg>
                          </button>
                          {%if @board.active.shared}
                            <button class="assignee" aria-label={"Assign " <> task.title} aria-haspopup="dialog" title={if(task.assignee, do: "Assigned to " <> task.assignee, else: "Assign task")} $click={:choose_assignee, task: Map.take(task, [:id, :title, :assignee])}>
                              {%if task.assignee}
                                <Avatar username={task.assignee} picture={Map.get(@board.pictures, task.assignee)} />
                              {%else}
                                <svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" aria-hidden="true">
                                  <circle cx="10" cy="7" r="4" /><path d="M3 21v-2a6 6 0 0 1 6-6h2a6 6 0 0 1 6 6v2M19 7v6m-3-3h6" />
                                </svg>
                              {/if}
                            </button>
                          {/if}
                          <button class="star" aria-label={"Star task " <> task.title} aria-pressed={if(task.starred, do: "true", else: "false")} title="Star task" $click={command: :star_task, params: %{list_id: @board.active.id, id: task.id}}>
                            {if(task.starred, do: "★", else: "☆")}
                          </button>
                          <button class="delete" aria-label={"Delete " <> task.title} $click={delete_event(task, @board.active.id)}>
                            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                              <path d="M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7m4-7v7" />
                            </svg>
                          </button>
                        </div>
                        {%if @removing == task.id}
                          <div class="mb-2 rounded-xl bg-paper p-3 text-sm">
                            <p>Delete this task and all its subtasks?</p>
                            <div class="mt-2 flex justify-end gap-3">
                              <button class="link" $click={:ask_delete, id: 0}>Cancel</button>
                              <button class="danger" $click={command: :delete_tree, params: %{list_id: @board.active.id, id: task.id, confirmed: true}}>Delete all</button>
                            </div>
                          </div>
                        {/if}
                        {%if @adding_to == task.id}
                          <form class="mb-2 ml-5" $submit={command: :add_subtask, params: %{list_id: @board.active.id, id: task.id}}>
                            <input name="title" aria-label="New subtask" placeholder="New subtask" autocomplete="off" required maxlength="200" />
                            <button class="add" type="submit">+ Add</button>
                          </form>
                        {/if}
                        {%if task.subtasks != []}
                          <div class="subtasks">
                            {%for {checked, steps} <- task.subtasks}
                              {%if checked and steps != []}
                                <button class="completed" aria-expanded={if(@hidden_done[task.id], do: "false", else: "true")} $click={:toggle_completed, id: task.id}>
                                  <span aria-hidden="true">›</span> Completed subtasks ({length(steps)})
                                </button>
                              {/if}
                              {%if steps != [] and !(checked and @hidden_done[task.id])}
                                <ul aria-label={"Subtasks of " <> task.title}>
                                  {%for step <- steps}
                                    <li class="task-row">
                                      <label>
                                        <input type="checkbox" checked={step.done} $change={command: :toggle, params: %{list_id: @board.active.id, id: step.id}} />
                                        <span>{step.title}</span>
                                      </label>
                                      <button class="delete" title="Delete subtask" aria-label={"Delete subtask " <> step.title} $click={command: :delete, params: %{list_id: @board.active.id, id: step.id}}>
                                        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M6 18L18 6" /></svg>
                                      </button>
                                    </li>
                                  {/for}
                                </ul>
                              {/if}
                            {/for}
                          </div>
                        {/if}
                      </li>
                    {/for}
                  </ul>
                {/if}
              {/for}
            {/if}
          {/if}
        </main>
      </div>
    {/if}
    """
  end

  # Group on the server: Hologram's client-side Enum.reject recurses per item.
  defp load_board(user_id, list_id) do
    board = Tasks.workspace(user_id, list_id)
    tasks = for task <- board.tasks, do: %{task | subtasks: sections(task.subtasks)}
    Map.merge(board, %{open_count: Enum.count(tasks, &(not &1.done)), tasks: sections(tasks)})
  end

  defp sections([]), do: []

  defp sections(tasks) do
    {done, open} = Enum.split_with(tasks, & &1.done)
    [{false, open}, {true, done}]
  end

  defp delete_event(%{id: id, subtasks: []}, list_id),
    do: [command: :delete, params: %{list_id: list_id, id: id}]

  defp delete_event(task, _list_id), do: [action: :ask_delete, params: %{id: task.id}]

  def action(:toggle_completed, %{id: id}, component) do
    hidden = component.state.hidden_done
    put_state(component, hidden_done: Map.put(hidden, id, !hidden[id]))
  end

  def action(:add_step, %{id: id}, component) do
    adding_to = if component.state.adding_to == id, do: 0, else: id
    put_state(component, adding_to: adding_to, removing: 0)
  end

  def action(:ask_delete, %{id: id}, component),
    do: put_state(component, removing: id, adding_to: 0)

  def action(:open_import, _, component) do
    JS.element(:import_lists) |> JS.call(:showModal, [])
    component
  end

  def action(:edit_profile, _, component) do
    JS.element(:profile) |> JS.call(:showModal, [])
    component
  end

  def action(:choose_assignee, %{task: task}, component) do
    JS.element(:assignment) |> JS.call(:showModal, [])
    put_state(component, assigning: task)
  end

  def action(:close_dialog, _, component) do
    JS.exec("document.querySelector('dialog[open]')?.close()")
    put_state(component, assigning: @no_task)
  end

  def action(:picture_saved, params, component) do
    action(:close_dialog, %{}, component)
    |> put_state(picture: params.picture, board: params.board)
  end

  def action(:pins_updated, %{lists: lists}, component) do
    put_state(component, board: Map.put(component.state.board, :lists, lists))
  end

  def action(:toggle_sidebar, _, component),
    do: put_state(component, sidebar_open: !component.state.sidebar_open)

  def action(:open_drawer, _, component), do: put_state(component, drawer_open: true)
  def action(:close_drawer, _, component), do: put_state(component, drawer_open: false)

  def action(:toggle_settings, _, component) do
    settings = if component.state.settings == "closed", do: "open", else: "closed"
    put_state(component, settings: settings, error: "")
  end

  def action(:ask_cleanup, _, component), do: put_state(component, settings: "cleanup")
  def action(:ask_removal, _, component), do: put_state(component, settings: "confirm")
  def action(:cancel_removal, _, component), do: put_state(component, settings: "open")

  def action(:edit, params, component),
    do: put_state(component, draft: params.event.value, error: "")

  def action(:name_list, params, component),
    do: put_state(component, new_list: params.event.value, error: "")

  def action(:invite, params, component),
    do: put_state(component, invite: params.event.value, error: "")

  def action(:failed, params, component), do: put_state(component, error: params.message)

  def action(:display, params, component) do
    action(:close_dialog, %{}, component)
    |> put_state(
      username: params.username,
      picture: params.picture,
      board: params.board,
      drawer_open: false,
      settings: params.settings,
      draft: "",
      adding_to: 0,
      removing: 0,
      hidden_done:
        if(params.username == component.state.username,
          do: component.state.hidden_done,
          else: %{}
        ),
      new_list: "",
      invite: "",
      notice: Map.get(params, :notice, ""),
      error: params.error
    )
  end

  def command(:authenticate, %{event: %{"username" => name, "password" => password}}, server) do
    case Accounts.sign_in(name, password) do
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
    |> put_action(:display, username: "", picture: "", board: %{}, error: "", settings: "closed")
  end

  def command(name, params, server) do
    case current_user(server) do
      nil ->
        command(:logout, %{}, server)

      user when name == :pin_list ->
        with %{list_id: id, pinned: pinned} <- params,
             {:ok, _} <- Tasks.edit(user.id, id, {:pin_list, pinned}) do
          put_action(server, :pins_updated, lists: Tasks.lists_for(user.id))
        else
          _ ->
            display(server, user, get_session(server, :selected), error: "Could not update pin.")
        end

      user when name in [:save_picture, :remove_picture] ->
        result =
          case {name, params} do
            {:save_picture, %{event: %{"pixels" => pixels}}} ->
              ProfilePictures.save(user.id, pixels)

            {:remove_picture, _} ->
              ProfilePictures.remove(user.id)

            _ ->
              {:error, "Choose a valid profile picture."}
          end

        case result do
          {:ok, picture} ->
            board = load_board(user.id, get_session(server, :selected))
            put_action(server, :picture_saved, picture: picture, board: board)

          {:error, message} ->
            display(server, user, get_session(server, :selected), error: message)
        end

      user ->
        settings = if name in [:share, :revoke, :rename, :icon], do: "open", else: "closed"

        case perform(user.id, name, params) do
          {:ok, list_id} ->
            display(server, user, list_id, settings: settings)

          {:ok, list_id, notice} ->
            display(server, user, list_id, notice: notice)

          {:error, message} ->
            display(server, user, get_session(server, :selected),
              settings: settings,
              error: message
            )
        end
    end
  end

  defp current_user(server),
    do: Accounts.current_user(server.user_id, get_session(server, :token))

  defp display(server, user, list_id, opts \\ []) do
    board = load_board(user.id, list_id)

    server
    |> put_session(:selected, board.active && board.active.id)
    |> put_action(:display,
      username: user.username,
      picture: user.picture,
      board: board,
      error: Keyword.get(opts, :error, ""),
      notice: Keyword.get(opts, :notice, ""),
      settings: Keyword.get(opts, :settings, "closed")
    )
  end

  defp perform(user, :import_lists, %{event: %{"export_data" => json}}) do
    with {:ok, stats} <- MicrosoftToDo.import_lists(user, json) do
      notice =
        "New lists: #{stats.created}. Items added: #{stats.added} (#{stats.done} completed). " <>
          "Duplicates skipped: #{stats.duplicates}." <>
          if(stats.nested > 0,
            do: " Existing items grouped as subtasks: #{stats.nested}.",
            else: ""
          )

      {:ok, stats.first, notice}
    end
  end

  defp perform(_, :select, %{list_id: id}), do: {:ok, id}
  defp perform(user, :create_list, %{event: %{"name" => name}}), do: Tasks.create_list(user, name)

  defp perform(user, :star_list, %{list_id: list}), do: Tasks.edit(user, list, :star_list)

  defp perform(user, :icon, %{list_id: list, icon: icon}),
    do: Tasks.edit(user, list, {:icon, icon})

  defp perform(user, :assign, %{list_id: list, id: id, member: username}),
    do: Tasks.edit(user, list, {:assign, id, username})

  defp perform(user, :rename, %{list_id: list, event: %{"name" => name}}),
    do: Tasks.edit(user, list, {:rename, name})

  defp perform(user, op, %{list_id: list, confirmed: true})
       when op in [:clear_completed, :remove_list],
       do: Tasks.edit(user, list, op)

  defp perform(user, :add, %{list_id: list, event: %{"title" => title}}),
    do: Tasks.edit(user, list, {:add, title})

  defp perform(user, :add_subtask, %{list_id: list, id: id, event: %{"title" => title}}),
    do: Tasks.edit(user, list, {:add_subtask, id, title})

  defp perform(user, :delete_tree, %{list_id: list, id: id, confirmed: true}),
    do: Tasks.edit(user, list, {:delete_tree, id})

  defp perform(user, :share, %{list_id: list, event: %{"member" => name}}),
    do: Tasks.edit(user, list, {:share, name})

  defp perform(user, :revoke, %{list_id: list, member: name}),
    do: Tasks.edit(user, list, {:revoke, name})

  defp perform(user, op, %{list_id: list, id: id}) when op in [:toggle, :delete, :star_task],
    do: Tasks.edit(user, list, {op, id})

  defp perform(_, _, _), do: {:error, "Invalid request."}
end
