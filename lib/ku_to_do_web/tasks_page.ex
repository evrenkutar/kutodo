defmodule KuToDoWeb.TasksPage do
  use Hologram.Page

  use Hologram.JS

  alias KuToDo.{Accounts, MicrosoftToDo, ProfilePictures, Tasks}
  alias KuToDoWeb.{Avatar, DueDate, InstallGuide, LocalTasks}

  route "/"
  layout KuToDoWeb.Layout

  state :username, :string, default: ""
  state :picture, :string, default: ""
  state :board, :map, default: %{}
  state :sidebar_open, :boolean, default: true
  state :drawer_open, :boolean, default: false
  state :drag_list, :integer, default: 0
  state :drop_list, :integer, default: 0
  state :settings, :string, default: "closed"
  state :draft, :string, default: ""
  state :expires, :integer, default: 0
  state :offline, :boolean, default: false
  state :night_mode, :string, default: "Auto"
  state :sync_status, :string, default: ""
  state :issues, :list, default: []
  state :step, :string, default: ""
  state :today, :string, default: ""
  state :note, :string, default: ""
  state :note_base, :string, default: ""
  state :editing_note, :boolean, default: false
  state :note_saved, :boolean, default: false
  state :task_action, :string, default: ""
  state :hidden_done, :map, default: %{}
  state :new_list, :string, default: ""
  state :list_name, :string, default: ""
  state :invite, :string, default: ""
  state :error, :string, default: ""
  state :notice, :string, default: ""
  state :progress, :string, default: ""
  state :positions, :map, default: %{}

  def init(_params, component, server) do
    component = put_action(component, :enable_refresh)

    case current_user(server) do
      nil ->
        component

      user ->
        put_state(component,
          username: user.username,
          expires: user.expires,
          picture: user.picture,
          board: load_board(user.id, get_session(server, :selected))
        )
    end
  end

  def template do
    ~HOLO"""
    <div $ref="refresh_hint" aria-live="polite" class="feedback"></div>
    <div aria-live="polite" class="feedback">{@progress}</div>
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
      <span class="wordmark" role="img" aria-label="KuToDo"></span>
      {%if @username != ""}
        <button class="account" aria-label="Preferences" title={"Preferences: " <> @username} aria-haspopup="dialog" $click="open_preferences">
          <Avatar username={@username} picture={@picture} />
          <span class="hidden truncate sm:inline">{@username}</span>
        </button>
      {/if}
    </header>
    <p class="mb-1 min-h-5 text-sm text-muted" aria-live="polite" id="sync-status">{@sync_status}</p>
    {%if @issues != []}
      <section role="alert" class="mb-4 space-y-2 rounded-xl border border-amber-300 bg-amber-50 p-3 text-sm">
        <strong>Some changes could not sync</strong>
        {%for issue <- @issues}
          <p>{issue.message}</p>
          {%if issue.text != ""}<pre class="whitespace-pre-wrap wrap-anywhere">{issue.text}</pre>{/if}
        {/for}
        <button class="link" $click="dismiss_issues">Dismiss</button>
      </section>
    {/if}
    {%if @username == ""}
      <main class="auth">
        <h1>Sign in</h1>
        <p>Keep personal lists private or share them with others.</p>
        <form method="post" $submit={:request, operation: :authenticate}>
          <label>Username<input name="username" autocomplete="username" required minlength="3" maxlength="32" /></label>
          <label>Password<input name="password" type="password" autocomplete="current-password" required minlength="12" maxlength="128" /></label>
          {%if @error != ""}<p role="alert">{@error}</p>{/if}
          <button disabled={@offline} class="add" type="submit">Sign in</button>
        </form>
        <p>Use a trusted device. Lists and notes are saved in this browser for offline use.</p>
        <KuToDoWeb.LegalLinks />
        <InstallGuide />
      </main>
    {%else}
      <dialog id="import-lists" $ref="import_lists" aria-labelledby="import-heading">
        <h2 id="import-heading">Import from Microsoft To Do</h2>
        <p class="mt-2 text-sm text-muted">Import open and completed tasks into private lists. Checklist steps become subtasks. Reimport the same files to group previously imported steps. Duplicate titles are skipped within each list or parent task.</p>
        <p class="mt-2 text-sm">Only import data you have permission to use. List names, tasks, status, importance and checklist data go to this server. KuToDo is independent of Microsoft.</p>
        <form method="post" $submit={:request, operation: :import_lists}>
          <label for="exports" class="font-semibold">Choose JSON files</label>
          <input id="exports" type="file" accept=".json,application/json" multiple required />
          <small>One list per file. Up to 50 files, 20 MB total, 5 MB of import data.</small>
          <p aria-live="polite" class="max-h-28 overflow-y-auto text-sm wrap-anywhere"></p>
          <input type="hidden" name="export_data" />
          <p role="alert" class="wrap-anywhere" hidden></p>
          <button class="add disabled:opacity-50" type="submit" disabled>Import</button>
        </form>
        <form method="dialog"><button class="link dismiss" $click={action: :close_dialog, delay: 1}>Cancel</button></form>
      </dialog>
      <dialog id="profile" $ref="profile" aria-labelledby="profile-heading">
        <div class="flex items-center justify-between">
          <h2 id="profile-heading">Preferences</h2>
          <form method="dialog" class="mt-0"><button class="link dismiss" $click={action: :close_dialog, delay: 1}>Close</button></form>
        </div>
        <fieldset class="my-4 border-b border-stone-200 pb-4">
          <legend class="font-semibold">Night mode</legend>
          <div class="my-2 grid grid-cols-3 gap-1 rounded-2xl bg-paper p-1">
            {%for mode <- ["Auto", "On", "Off"]}
              <button class="min-h-11 text-sm font-semibold aria-pressed:bg-pine aria-pressed:text-white" aria-pressed={if(@night_mode == mode, do: "true", else: "false")} $click={:night_mode, mode: mode}>{mode}</button>
            {/for}
          </div>
          <small>Auto follows your device’s appearance.</small>
        </fieldset>
        <h3 class="font-semibold">Profile picture</h3>
        <form method="post" $submit={:request, operation: :save_picture}>
          <div class="preview">
            <Avatar username={@username} picture={@picture} />
            <canvas hidden width="96" height="96" aria-label="Picture preview"></canvas>
          </div>
          <strong class="text-center wrap-anywhere">{@username}</strong>
          <label for="photo">Choose a picture</label>
          <input disabled={@offline} id="photo" type="file" accept="image/jpeg,image/png,image/webp" required aria-describedby="formats" />
          <small id="formats">JPEG, PNG or WebP up to 10 MB. People on lists shared with you can see your picture.</small>
          <input type="hidden" name="pixels" />
          <p role="alert" hidden></p>
          <button class="add disabled:opacity-50" type="submit" disabled>Save picture</button>
        </form>
        <div class="mt-2 flex justify-end">
          {%if @picture != ""}<button disabled={@offline} class="link text-red-700" $click={:request, operation: :remove_picture}>Remove picture</button>{/if}
        </div>
        <div class="mt-3 border-t border-stone-200 pt-3">
          {%if @error != ""}<p role="alert">{@error}</p>{/if}
          <button disabled={@offline} class="link w-full disabled:opacity-50" $click="sign_out">Sign out</button>
          <KuToDoWeb.LegalLinks />
        </div>
      </dialog>
      {%if @board.active}
        <dialog class="task-card" $ref="task_card" aria-labelledby="task-heading" aria-busy={if(@board.detail, do: "false", else: "true")}>
          <div class="sticky top-0 flex items-center justify-between gap-3 border-b border-stone-200 bg-white px-5 py-2">
            <span class="truncate text-sm font-semibold text-muted">{@board.active.name}</span>
            <form method="dialog" class="mt-0"><button class="link dismiss" $click={action: :close_dialog, delay: 1}>Close</button></form>
          </div>
          <h2 id="task-heading" class="px-5 pt-5 text-2xl wrap-anywhere">{if(@board.detail, do: @board.detail.title, else: "")}</h2>
          <p class="task-loading p-5 text-muted" aria-live="polite">Loading task…</p>
          {%if @board.detail}
            <div class="task-detail space-y-5 p-5">
              {%if @error != ""}<p role="alert">{@error}</p>{/if}
              <DueDate task={@board.detail} today={@today} edit={true} />
              {%if @board.active.shared or @board.detail.assignee != nil}
                <fieldset>
                  <legend class="mb-2 text-sm font-semibold">Assign to</legend>
                  <div class="flex flex-wrap gap-2">
                    {%for member <- @board.members}
                      <button class="choice" aria-pressed={if(@board.detail.assignee == member, do: "true", else: "false")} $click={:queue, kind: "assign", id: @board.detail.id, value: member}>
                        <Avatar username={member} picture={picture(@board, member)} />
                        {member}
                        {%if @board.detail.assignee == member}<span aria-hidden="true">✓</span>{/if}
                      </button>
                    {/for}
                    {%if @board.detail.assignee}
                      <button class="link px-2" $click={:queue, kind: "assign", id: @board.detail.id, value: ""}>Unassign</button>
                    {/if}
                  </div>
                </fieldset>
              {/if}
              <section>
                <h3 class="text-sm font-semibold">Subtasks</h3>
                <form class="mt-2 flex-row" $submit={:queue, kind: "step", parent: @board.detail.id}>
                  <input name="title" aria-label="New subtask" placeholder="New subtask" autocomplete="off" required maxlength="200" value={@step} $change="edit_step" />
                  <button class="add" type="submit">+ Add</button>
                </form>
                <div class="subtasks">
                  {%for [checked, steps] <- @board.detail.subtasks}
                    {%if checked and steps != []}
                      <button class="completed" aria-expanded={if(@hidden_done[@board.detail.id], do: "false", else: "true")} $click={:toggle_completed, id: @board.detail.id}>
                        <span aria-hidden="true">›</span> Completed subtasks ({length(steps)})
                      </button>
                    {/if}
                    {%if steps != [] and !(checked and @hidden_done[@board.detail.id])}
                      <ul aria-label={"Subtasks of " <> @board.detail.title}>
                        {%for step <- steps}
                          <li class="task-row flex-wrap">
                          <input type="checkbox" aria-label={step.title} checked={step.done} $change={:queue, kind: "done", parent: @board.detail.id, id: step.id, value: !step.done} />
                          <span class="min-w-0 flex-1 px-3 wrap-anywhere">{step.title}</span>
                            <button class="delete" title="Delete subtask" aria-label={"Delete subtask " <> step.title} $click={:queue, kind: "delete", parent: @board.detail.id, id: step.id, value: []}>
                              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M6 18L18 6" /></svg>
                            </button>
                          <details class="min-w-0 open:basis-full">
                            <summary class="flex min-h-11 min-w-11 cursor-pointer list-none items-center justify-center gap-1 text-pine [&::-webkit-details-marker]:hidden" title="Set due date">
                              <svg class="size-5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
                                <rect x="3" y="5" width="18" height="16" rx="2" />
                                <path d="M7 3v4M17 3v4M3 10h18" />
                              </svg>
                              {%if step[:due_date]}<DueDate task={step} today={@today} />{%else}<span class="sr-only">Set due date for {step.title}</span>{/if}
                              </summary>
                              <DueDate task={step} today={@today} edit={true} parent={@board.detail.id} />
                            </details>
                          </li>
                        {/for}
                      </ul>
                    {/if}
                  {/for}
                </div>
              </section>
              {%if @board.detail.note == "" or @editing_note}
                <form class="gap-2" $submit={:queue, kind: "note", id: @board.detail.id}>
                  <label class="text-sm font-semibold" for="task-note">Note</label>
                  <textarea id="task-note" name="note" rows="3" maxlength="4000" placeholder="Add a note…" value={@note} $change="edit_note"></textarea>
                  <div class="flex flex-wrap items-center justify-end gap-2">
                    <small class="mr-auto" aria-live="polite">
                      {%if @note != @board.detail.note}Unsaved changes{%else}{%if @note_saved}Note deleted{/if}{/if}
                    </small>
                    {%if @board.detail.note != ""}
                      <button class="link" type="button" $click="cancel_note">Cancel</button>
                    {/if}
                    <button class="add py-2 text-sm disabled:cursor-default disabled:opacity-50" type="submit" disabled={@note == @board.detail.note}>Save note</button>
                  </div>
                </form>
              {%else}
                <section aria-label="Note">
                  <div class="flex items-center gap-3">
                    <h3 class="mr-auto text-sm font-semibold">Note</h3>
                    <button class="link" aria-label="Edit note" $click="start_note_edit">Edit</button>
                    <button class="link text-red-700" aria-label="Delete note" $click={:queue, kind: "note", id: @board.detail.id, value: ""}>Delete</button>
                  </div>
                  <p class="rounded-xl bg-paper p-3 whitespace-pre-wrap wrap-anywhere">{@board.detail.note}</p>
                  {%if @note_saved}<small aria-live="polite">{if(@offline, do: "Saved on this device", else: "Note saved")}</small>{/if}
                </section>
              {/if}
              <div class="border-t border-stone-200 pt-3 text-sm">
                {%if @task_action == "delete"}
                  <p>{if(@board.detail.subtasks == [], do: "Delete this task?", else: "Delete this task and all its subtasks?")}</p>
                  <div class="mt-2 flex justify-end gap-3">
                    <button class="link dismiss" $click={:task_action, kind: ""}>Cancel</button>
                  {%if @board.detail.subtasks == []}
                    <button class="danger" $click={:queue, kind: "delete", id: @board.detail.id}>Delete</button>
                  {%else}
                    <button class="danger" $click={:queue, kind: "delete", id: @board.detail.id}>Delete all</button>
                  {/if}
                  </div>
                {/if}
                {%if @task_action in ["move", "clone"]}
                  <form class="mt-0" $submit={:queue, kind: @task_action, id: @board.detail.id}>
                    <label for="destination" class="font-semibold">{if(@task_action == "move", do: "Move to", else: "Clone to")}</label>
                    <select id="destination" name="destination" required class="w-full min-w-0 rounded-xl border border-stone-300 bg-white p-3 text-base">
                      <option value="" disabled selected>Choose another list</option>
                      {%for list <- @board.lists}
                        {%if list.id != @board.active.id}
                          <option value={list.id}>{list.name}{if(list.shared, do: " (Shared)", else: "")}</option>
                        {/if}
                      {/for}
                    </select>
                    <div class="flex items-center justify-end gap-3">
                      <button type="button" class="link dismiss" $click={:task_action, kind: ""}>Cancel</button>
                      <button type="submit" class="add py-2 disabled:opacity-50" disabled={@note != @board.detail.note or @step != ""}>{if(@task_action == "move", do: "Move", else: "Clone")}</button>
                    </div>
                    {%if @note != @board.detail.note or @step != ""}<small>Finish your note or subtask first.</small>{/if}
                  </form>
                {/if}
                {%if @task_action == ""}
                  <div class="flex flex-wrap items-center gap-3">
                    <button class="link disabled:opacity-50" disabled={length(@board.lists) < 2} $click={:task_action, kind: "move"}>Move</button>
                    <button class="link disabled:opacity-50" disabled={length(@board.lists) < 2} $click={:task_action, kind: "clone"}>Clone</button>
                    <button class="link ml-auto text-red-700" $click={:task_action, kind: "delete"}>Delete task</button>
                  </div>
                  {%if length(@board.lists) < 2}<small>Create another list to move or clone tasks.</small>{/if}
                {/if}
              </div>
            </div>
          {/if}
        </dialog>
      {/if}
      <div class="workspace">
        {%if @drawer_open}
          <button class="backdrop" tabindex="-1" aria-label="Dismiss lists" $click="close_drawer"></button>
        {/if}
        <aside id="lists" class="sidebar" data-sidebar={if(@sidebar_open, do: "open", else: "closed")} data-drawer={if(@drawer_open, do: "open", else: "closed")}>
          <div class="flex items-center justify-between">
            <h2 class="mt-0 px-2">Lists</h2>
            <button class="menu-toggle dismiss grid md:hidden" aria-label="Close lists" $click="close_drawer">
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
                <path d="M5 5l14 14M5 19L19 5" />
              </svg>
            </button>
          </div>
          <nav aria-label="Lists">
            {%for list <- @board.lists}
              <div class="list-row" data-list={list.id} draggable={if(length(@board.lists) > 1, do: "true", else: "false")}
                data-drop={drop_marker(@board.lists, list, @drag_list, @drop_list)}
                $data_transfer={effects_allowed: :move, drop_effect: :move}
                $drag_start={:drag_list, id: list.id} $drag_end="cancel_drag"
                $drag_enter={:over_list, id: list.id} $drag_leave={:leave_list, id: list.id}
                $drop={:drop_list, id: list.id}>
                <button aria-current={if(list.id == @board.active.id, do: "true", else: "false")} $click={:select_list, id: list.id}
                  aria-keyshortcuts="Alt+ArrowUp Alt+ArrowDown"
                  $key_down.alt+arrow_up.prevent_default={:shift_list, id: list.id, by: -1}
                  $key_down.alt+arrow_down.prevent_default={:shift_list, id: list.id, by: 1}>
                  {%if list.icon != ""}<span aria-hidden="true">{list.icon}</span>{/if}
                  <span class="min-w-0 flex-1">{list.name} <small>{if(list.shared, do: "Shared", else: "Private")}</small></span>
                  {%if list.starred}<span class="favorite" aria-label="Starred">★</span>{/if}
                </button>
                {%if length(@board.lists) > 1}
                  <span class="list-grip" title="Drag to reorder within starred or other lists" aria-hidden="true"
                    $pointer_down={:grip_start, id: list.id} $pointer_move.throttle(40)="grip_move"
                    $pointer_up="grip_end" $pointer_cancel="grip_cancel">
                    <svg class="pointer-events-none" width="16" height="20" viewBox="0 0 16 20" stroke="currentColor" stroke-width="3" stroke-linecap="round">
                      <path d="M5 4h0m6 0h0M5 10h0m6 0h0M5 16h0m6 0h0" />
                    </svg>
                  </span>
                {/if}
              </div>
            {/for}
          </nav>
          <form class="new-list" $submit={:request, operation: :create_list}>
            <input disabled={@offline} name="name" placeholder="New list name" aria-label="New list name" required maxlength="60" value={@new_list} $change="name_list" />
            <button disabled={@offline} class="add" type="submit">+ New list</button>
          </form>
          <button disabled={@offline} class="link" aria-haspopup="dialog" $click="open_import">Import lists</button>
          <InstallGuide />
        </aside>
        <main aria-labelledby="heading">
          {%if @notice != ""}<p class="mb-4 rounded-xl bg-mint px-4 py-3 text-sm text-pine" aria-live="polite">{@notice}</p>{/if}
          {%if @board.active}
            <div class="heading">
              <h1 id="heading">{%if @board.active.icon != ""}<span aria-hidden="true">{@board.active.icon} </span>{/if}{@board.active.name}</h1>
              <button disabled={@offline} class="star ml-auto" aria-label="Star list" aria-pressed={if(@board.active.starred, do: "true", else: "false")} title="Star list" $click={:request, operation: :star_list, list_id: @board.active.id}>
                {if(@board.active.starred, do: "★", else: "☆")}
              </button>
              <button disabled={@offline} class="menu-toggle grid" aria-label="List settings" title="List settings" aria-expanded={if(@settings == "closed", do: "false", else: "true")} $click="toggle_settings">
                <svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" aria-hidden="true">
                  <path d="M10 2h4l.5 2.5 1.5.6 2.1-1.3 2.8 2.8-1.3 2.1.6 1.5L22 10.5v3l-2.5.5-.6 1.5 1.3 2.1-2.8 2.8-2.1-1.3-1.5.6L13.5 22h-3l-.5-2.5-1.5-.6-2.1 1.3-2.8-2.8 1.3-2.1-.6-1.5L2 13.5v-3l2.5-.5.6-1.5-1.3-2.1 2.8-2.8 2.1 1.3 1.5-.6Z" />
                  <circle cx="12" cy="12" r="3.5" />
                </svg>
              </button>
            </div>
            <div class="access">
              <span role="status">{@board.open_count} open</span>
              <span>{if(@board.active.shared, do: "Shared", else: "Private")}</span>
              <button class="link" $click="refresh_list">Refresh</button>
            </div>
            {%if @settings != "closed"}
              <section class="settings" aria-label="List settings">
                {%if @settings == "confirm"}
                  <p role="alert">Remove <strong>“{@board.active.name}”</strong>? This permanently deletes the list and all its tasks for everyone.</p>
                  <div class="flex flex-wrap justify-end gap-3">
                    <button class="link dismiss" $click="cancel_removal">Cancel</button>
                    <button disabled={@offline} class="danger" $click={:request, operation: :remove_list, list_id: @board.active.id, confirmed: true}>Confirm removal</button>
                  </div>
                {%else}
                  <fieldset class="icons">
                    <legend>List icon</legend>
                    {%for {icon, label} <- Tasks.icons()}
                      <button disabled={@offline} aria-label={label} title={label} aria-pressed={if(icon == @board.active.icon, do: "true", else: "false")} $click={:request, operation: :icon, list_id: @board.active.id, icon: icon}>
                        {if(icon == "", do: "∅", else: icon)}
                      </button>
                    {/for}
                  </fieldset>
                  <label for="list-name">Rename list</label>
                  <form $submit={:request, operation: :rename, list_id: @board.active.id}>
                    <input disabled={@offline} id="list-name" name="name" required maxlength="60" value={@list_name} $change="edit_list_name" />
                    <button disabled={@offline} class="add" type="submit">Rename</button>
                  </form>
                  <label for="member">Share list</label>
                  <form $submit={:request, operation: :share, list_id: @board.active.id}>
                    <input disabled={@offline} id="member" name="member" placeholder="Username" aria-label="Member username" required maxlength="32" value={@invite} $change="invite" />
                    <button disabled={@offline} class="add" type="submit">Share</button>
                  </form>
                  <p class="text-sm text-muted">Everyone on this list is an admin and can share or delete it.</p>
                  {%for member <- @board.members}
                    {%if member != @username}
                      <p class="member">{member} <button disabled={@offline} class="link" $click={:request, operation: :revoke, list_id: @board.active.id, member: member}>Remove access</button></p>
                    {/if}
                  {/for}
                  {%if @settings == "cleanup"}
                    <p role="alert">Permanently delete all completed tasks and subtasks in <strong>“{@board.active.name}”</strong> for everyone? Open subtasks of deleted tasks will become top-level tasks.</p>
                    <div class="flex flex-wrap justify-end gap-3">
                      <button class="link dismiss" $click="cancel_removal">Cancel</button>
                      <button disabled={@offline} class="danger" $click={:request, operation: :clear_completed, list_id: @board.active.id, confirmed: true}>Delete completed items</button>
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
            <form $submit={:queue, kind: "add"}>
              <input name="title" aria-label="New task" placeholder="What needs doing?" autocomplete="off" required maxlength="200" value={@draft} $change="edit" />
              <button class="add" type="submit">+ Add</button>
            </form>
            {%if @board.tasks == []}
              <div class="empty">
                <svg width="94" height="82" viewBox="0 0 94 82" fill="none" aria-hidden="true">
                  <circle cx="47" cy="41" r="38" fill="var(--color-mint)" />
                  <g stroke="var(--color-pine)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">
                    <rect x="25" y="16" width="44" height="53" rx="6" fill="var(--color-white)" />
                    <path d="M37 11v10m20-10v10M35 35l3 3 5-6m6 3h10M35 51l3 3 5-6m6 3h10" />
                    <path d="M77 24l6-4m-5 12h8M14 54l-5 4" />
                  </g>
                </svg>
                <h2>Your list is empty</h2>
                <p>Add a task above to get started.</p>
              </div>
            {%else}
              {%for [done, tasks, total, page, last] <- LocalTasks.pages(@board.tasks, @positions)}
                {%if done and tasks != []}
                  <button class="completed" aria-expanded={if(@hidden_done[0], do: "false", else: "true")} $click={:toggle_completed, id: 0}>
                    <span aria-hidden="true">›</span> Completed ({total})
                  </button>
                {/if}
                {%if tasks != [] and !(done and @hidden_done[0])}
                  <ul class="tasks" id={if(done, do: "completed-tasks", else: "open-tasks")}>
                    {%for task <- tasks}
                      <li class="task-row flex-wrap" data-task={task.id} data-group={if(task.starred, do: "starred", else: "other")}>
                        <input type="checkbox" aria-label={task.title} checked={task.done} $change={:queue, kind: "done", id: task.id, value: !task.done} />
                        <button class="task-title" aria-haspopup="dialog" $click={:open_task, task: task}>
                          <span>{task.title}</span>
                          {%if task.subtasks != []}
                            <svg role="img" aria-label="Has subtasks" class="ml-auto size-5 shrink-0 text-muted" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                              <path d="M2 6l2 2 4-4M11 6h11M2 16l2 2 4-4M11 16h11" />
                            </svg>
                          {/if}
                          {%if task.assignee}
                            <span title={"Assigned to " <> task.assignee}>
                              <span class="sr-only">Assigned to {task.assignee}</span>
                              <Avatar username={task.assignee} picture={picture(@board, task.assignee)} />
                            </span>
                          {/if}
                        </button>
                        {%if length(tasks) > 1}
                          <button type="button" class="task-grip grid size-9 touch-none cursor-grab place-items-center rounded-lg text-muted select-none hover:bg-mint active:cursor-grabbing" aria-label={"Reorder " <> task.title} title="Drag or use up and down arrows" aria-keyshortcuts="ArrowUp ArrowDown">⠿</button>
                        {/if}
                        <button class="star" aria-label={"Star task " <> task.title} aria-pressed={if(task.starred, do: "true", else: "false")} title="Star task" $click={:queue, kind: "starred", id: task.id, value: !task.starred}>
                          {if(task.starred, do: "★", else: "☆")}
                        </button>
                        {%if task[:due_date]}
                          <div class="basis-full pb-1 pl-8"><DueDate task={task} today={@today} /></div>
                        {/if}
                        {%if task.note && task.note != ""}
                          <span class="min-w-0 basis-full pr-3 pb-1 pl-8 text-sm leading-4 whitespace-pre-wrap text-muted wrap-anywhere">{task.note}</span>
                        {/if}
                      </li>
                    {/for}
                  </ul>
                  {%if last > 1}
                    <div class="flex items-center justify-center gap-2 text-sm" role="group" aria-label={if(done, do: "Completed task pages", else: "Open task pages")}>
                      <button class="link disabled:opacity-40" disabled={page == 1} $click={:turn_page, done: done, page: 1}>First</button>
                      <button class="link disabled:opacity-40" disabled={page == 1} $click={:turn_page, done: done, page: page - 1}>Previous</button>
                      <span aria-live="polite">{page} / {last}</span>
                      <button class="link disabled:opacity-40" disabled={page == last} $click={:turn_page, done: done, page: page + 1}>Next</button>
                      <button class="link disabled:opacity-40" disabled={page == last} $click={:turn_page, done: done, page: last}>Last</button>
                    </div>
                  {/if}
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
  def load_board(user_id, list_id) do
    board = Tasks.workspace(user_id, list_id, :sync)
    rows = Enum.map(board.tasks, fn task -> %{task | subtasks: sections(task.subtasks)} end)

    Map.merge(board, %{
      pictures: Enum.map(board.pictures, fn {name, key} -> [name, key] end),
      open_count: Enum.count(rows, &(not &1.done)),
      tasks: sections(rows),
      detail: nil
    })
  end

  defp sections([]), do: []

  defp sections(tasks) do
    {done, open} = Enum.split_with(tasks, & &1.done)
    [[false, open], [true, done]]
  end

  defp picture(board, name) do
    Enum.find_value(board.pictures, "", fn [user, key] -> if name == user, do: key end)
  end

  def action(:enable_refresh, _, component) do
    KuToDoWeb.PullToRefresh.install()
    state = component.state
    JS.call(:KuStore, :start, [state.username, state.expires, state.board])
    JS.call(:KuTaskCard, :mount, [])
    component
  end

  def action(:toggle_completed, %{id: id}, component) do
    hidden = component.state.hidden_done
    put_state(component, hidden_done: Map.put(hidden, id, !hidden[id]))
  end

  def action(:edit_step, params, component),
    do: put_state(component, step: params.event.value, error: "")

  def action(:start_note_edit, _, component),
    do: put_state(component, editing_note: true, note_saved: false)

  def action(:cancel_note, _, component) do
    note = component.state.board.detail.note
    put_state(component, editing_note: false, note: note, note_base: note)
  end

  def action(:edit_note, params, component),
    do: put_state(component, editing_note: true, note: params.event.value, note_saved: false)

  def action(:task_action, %{kind: kind}, component), do: put_state(component, task_action: kind)

  def action(:open_import, _, component) do
    JS.element(:import_lists) |> JS.call(:showModal, [])
    component
  end

  def action(:open_preferences, _, component) do
    JS.element(:profile) |> JS.call(:showModal, [])
    put_state(component, error: "", night_mode: JS.call(:KuTheme, :get, []))
  end

  def action(:night_mode, %{mode: mode}, component) do
    JS.call(:KuTheme, :set, [mode])
    put_state(component, :night_mode, mode)
  end

  def action(:turn_page, %{done: done, page: page}, component) do
    id = if done, do: "completed-tasks", else: "open-tasks"
    JS.call(:document, :getElementById, [id]) |> JS.call(:scrollIntoView, [])
    put_state(component, positions: Map.put(component.state.positions, done, page))
  end

  def action(:open_task, %{task: task}, component) do
    dialog = JS.element(:task_card)
    JS.call(dialog, :showModal, [])
    JS.set(dialog, :scrollTop, 0)

    put_state(component,
      board: %{component.state.board | detail: task},
      step: "",
      note: task.note,
      note_base: task.note,
      editing_note: false,
      note_saved: false,
      task_action: "",
      error: "",
      notice: ""
    )
  end

  def action(:queue, params, component) do
    board = component.state.board
    parent = Map.get(params, :parent)
    kind = params.kind

    value =
      case kind do
        "set_due_date" -> DueDate.value(params)
        "note" -> params[:value] || params.event["note"]
        name when name in ["move", "clone"] -> String.to_integer(params.event["destination"])
        "delete" when is_nil(parent) -> LocalTasks.children(board.detail)
        name when name in ["add", "step"] -> String.trim(params.event["title"])
        _ -> params.value
      end

    op = %{
      kind: kind,
      value: value,
      list: board.active.id,
      key: JS.call(:KuStore, :key, []),
      id: Map.get(params, :id, parent),
      parent: parent,
      base:
        case kind do
          "note" ->
            component.state.note_base

          name when name in ["move", "clone"] ->
            [board.detail.note, LocalTasks.children(board.detail)]

          _ ->
            nil
        end
    }

    cond do
      kind in ["add", "step"] and value == "" ->
        put_state(component, error: "Enter a title.")

      JS.call(:KuStore, :enqueue, [component.state.username, op]) ->
        updated =
          install_board(component, LocalTasks.replay(op, board))
          |> put_state(error: "", notice: "", task_action: "")

        case kind do
          "add" ->
            put_state(updated, draft: "", positions: Map.delete(updated.state.positions, false))

          "step" ->
            put_state(updated, step: "")

          "clone" ->
            JS.element(:task_card) |> JS.call(:close, [])
            put_state(updated, board: %{board | detail: nil})

          "note" ->
            put_state(updated,
              editing_note: false,
              note_saved: true,
              note: value,
              note_base: value
            )

          _ ->
            updated
        end

      true ->
        put_state(component,
          error: "Could not save this change. Check device storage and sign-in."
        )
    end
  end

  def action(:sync_board, params, component) do
    if component.state.username in ["", params.username] do
      board = Enum.reduce(params.pending, params.board, &LocalTasks.replay/2)

      component
      |> put_state(
        username: params.username,
        expires: params.expires,
        notice: params[:notice] || component.state.notice
      )
      |> install_board(board)
    else
      component
    end
  end

  def action(:sync_status, params, component) do
    put_state(component,
      today: params.today,
      offline: params.offline,
      sync_status: params.status,
      issues: params.issues
    )
  end

  def action(:dismiss_issues, _, component) do
    JS.call(:KuStore, :dismiss, [])
    put_state(component, issues: [])
  end

  # Dismiss the submitting form now, never whichever dialog is open at reply time.
  def action(:request, %{operation: name} = params, component) do
    progress =
      case name do
        :authenticate ->
          "Signing in…"

        :create_list ->
          "Creating list…"

        :import_lists ->
          JS.element(:import_lists) |> JS.call(:close, [])
          "Importing lists…"

        op when op in [:save_picture, :remove_picture] ->
          JS.element(:profile) |> JS.call(:close, [])
          "Updating picture…"

        :remove_list ->
          "Removing list…"

        :clear_completed ->
          "Deleting completed items…"

        _ ->
          "Saving list…"
      end

    settings =
      if name in [:remove_list, :clear_completed], do: "closed", else: component.state.settings

    component
    |> put_state(
      progress: progress,
      error: "",
      notice: "",
      drawer_open: false,
      settings: settings
    )
    |> put_command(name, Map.delete(params, :operation))
  end

  def action(:sign_out, _, component) do
    if JS.call(:KuStore, :canSignOut, []) do
      JS.element(:profile) |> JS.call(:close, [])
      component |> put_state(progress: "Signing out…") |> put_command(:logout)
    else
      put_state(component, error: "Wait for pending changes to sync before signing out.")
    end
  end

  def action(:drag_list, %{id: id}, component),
    do: put_state(component, drag_list: id, drop_list: 0)

  def action(:cancel_drag, _, component), do: put_state(component, drag_list: 0, drop_list: 0)
  def action(:over_list, %{id: id}, component), do: put_state(component, drop_list: id)

  def action(:leave_list, %{id: id}, component) do
    if component.state.drop_list == id, do: put_state(component, drop_list: 0), else: component
  end

  def action(:drop_list, %{id: target}, component) do
    id = component.state.drag_list
    component = action(:cancel_drag, %{}, component)
    reorder(component, id, target)
  end

  # Touch pointers are captured by the grip. Hit-test the row under the finger
  # instead of relying on a browser-specific long press to start a native drag.
  def action(:grip_start, %{event: %{pointer_type: :touch}} = params, component),
    do: action(:drag_list, params, component)

  def action(:grip_move, %{event: %{pointer_type: :touch} = event}, component) do
    if component.state.drag_list != 0,
      do: put_state(component, drop_list: row_at(event)),
      else: component
  end

  def action(:grip_end, %{event: %{pointer_type: :touch} = event}, component),
    do: action(:drop_list, %{id: row_at(event)}, component)

  def action(:grip_cancel, %{event: %{pointer_type: :touch}}, component),
    do: action(:cancel_drag, %{}, component)

  def action(name, _, component) when name in [:grip_start, :grip_move, :grip_end, :grip_cancel],
    do: component

  def action(:shift_list, %{id: id, by: by}, component) do
    lists = component.state.board.lists
    index = Enum.find_index(lists, &(&1.id == id)) + by
    target = if index >= 0, do: Enum.at(lists, index)
    if target, do: reorder(component, id, target.id), else: component
  end

  def action(:select_list, %{id: id}, component) do
    if component.state.offline do
      if JS.call(:KuStore, :select, [id]) do
        put_state(component,
          drawer_open: false,
          settings: "closed",
          draft: "",
          error: "",
          notice: ""
        )
      else
        put_state(component, drawer_open: false, error: "Open this list online first.")
      end
    else
      component
      |> put_state(
        drawer_open: false,
        settings: "closed",
        progress: "Opening list…",
        error: "",
        notice: ""
      )
      |> put_command(:select, list_id: id)
    end
  end

  def action(:refresh_list, _, component) do
    JS.call(:KuStore, :refresh, [])
    put_state(component, settings: "closed", error: "", notice: "")
  end

  # method="dialog" dismisses immediately. Run cleanup in the next Hologram
  # action, unless the user has already opened another card.
  def action(:close_dialog, _, component) do
    if JS.call(:document, :querySelector, ["dialog[open]"]) do
      component
    else
      put_state(component,
        board: Map.put(component.state.board, :detail, nil),
        task_action: "",
        note: "",
        step: "",
        error: ""
      )
    end
  end

  def action(:picture_saved, params, component) do
    JS.call(:KuStore, :start, [component.state.username, component.state.expires, params.board])

    component
    |> put_state(picture: params.picture, progress: "", error: "")
    |> install_board(params.board)
  end

  def action(:toggle_sidebar, _, component),
    do: put_state(component, sidebar_open: !component.state.sidebar_open)

  def action(:open_drawer, _, component), do: put_state(component, drawer_open: true)
  def action(:close_drawer, _, component), do: put_state(component, drawer_open: false)

  def action(:toggle_settings, _, component) do
    settings = if component.state.settings == "closed", do: "open", else: "closed"

    put_state(component,
      settings: settings,
      list_name: component.state.board.active.name,
      error: ""
    )
  end

  def action(:ask_cleanup, _, component), do: put_state(component, settings: "cleanup")
  def action(:ask_removal, _, component), do: put_state(component, settings: "confirm")
  def action(:cancel_removal, _, component), do: put_state(component, settings: "open")

  def action(:edit, params, component),
    do: put_state(component, draft: params.event.value, error: "")

  def action(:name_list, params, component),
    do: put_state(component, new_list: params.event.value, error: "")

  def action(:edit_list_name, params, component),
    do: put_state(component, list_name: params.event.value, error: "")

  def action(:invite, params, component),
    do: put_state(component, invite: params.event.value, error: "")

  def action(:failed, params, component),
    do: put_state(component, progress: "", error: params.message)

  def action(:display, params, component) do
    expires = Map.get(params, :expires, 0)
    JS.call(:KuStore, :start, [params.username, expires, params.board])

    # Merge same-list replies into the current card, including any unsaved note.
    component =
      if params.username == "" do
        put_state(component,
          board: %{},
          positions: %{},
          list_name: "",
          settings: "closed",
          drawer_open: false,
          hidden_done: %{},
          draft: "",
          note: "",
          step: ""
        )
      else
        install_board(component, params.board)
      end

    put_state(component,
      username: params.username,
      expires: expires,
      picture: params.picture,
      new_list: "",
      invite: "",
      progress: "",
      notice: Map.get(params, :notice, ""),
      error: params.error
    )
  end

  defp row_at(event) do
    point = JS.call(:document, :elementFromPoint, [event.client_x, event.client_y])
    row = point && JS.call(point, :closest, ["[data-list]"])
    if row, do: String.to_integer(JS.call(row, :getAttribute, ["data-list"])), else: 0
  end

  defp drop_marker(lists, list, source, target) do
    cond do
      list.id == source ->
        "source"

      list.id == target and Enum.any?(lists, &(&1.id == source and &1.starred == list.starred)) ->
        KuToDo.ListOrder.side(lists, source, target)

      true ->
        ""
    end
  end

  defp reorder(component, id, target) do
    lists = component.state.board.lists
    side = KuToDo.ListOrder.side(lists, id, target)

    if KuToDo.ListOrder.move(lists, id, target, side) do
      action(:queue, %{kind: "list_order", id: id, value: [target, side]}, component)
    else
      component
    end
  end

  defp install_board(component, board) do
    state = component.state

    component =
      if get_in(state.board, [:active, :id]) == get_in(board, [:active, :id]),
        do: component,
        else: put_state(component, positions: %{}, settings: "closed", draft: "")

    previous = Map.get(state.board, :detail)
    task = previous && LocalTasks.find(board.tasks, previous.id)

    cond do
      task ->
        if state.note == previous.note do
          put_state(component,
            board: %{board | detail: task},
            note: task.note,
            note_base: task.note,
            note_saved: state.note_saved and task.note == previous.note
          )
        else
          put_state(component, board: %{board | detail: task})
        end

      previous ->
        JS.exec("document.querySelector('.task-card[open]')?.close()")
        put_state(component, board: %{board | detail: nil}, task_action: "", step: "", note: "")

      true ->
        put_state(component, board: board)
    end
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
    |> put_action(:display, username: "", picture: "", board: %{}, error: "")
  end

  def command(name, params, server) do
    case current_user(server) do
      nil ->
        command(:logout, %{}, server)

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
        case perform(user.id, name, params) do
          {:ok, list_id} ->
            display(server, user, list_id)

          {:ok, list_id, notice} ->
            display(server, user, list_id, notice: notice)

          {:error, message} ->
            display(server, user, get_session(server, :selected), error: message)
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
      expires: user.expires,
      picture: user.picture,
      board: board,
      error: Keyword.get(opts, :error, ""),
      notice: Keyword.get(opts, :notice, "")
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

  defp perform(user, :rename, %{list_id: list, event: %{"name" => name}}),
    do: Tasks.edit(user, list, {:rename, name})

  defp perform(user, op, %{list_id: list, confirmed: true})
       when op in [:clear_completed, :remove_list],
       do: Tasks.edit(user, list, op)

  defp perform(user, :add, %{list_id: list, event: %{"title" => title}}),
    do: Tasks.edit(user, list, {:add, title})

  defp perform(user, :share, %{list_id: list, event: %{"member" => name}}),
    do: Tasks.edit(user, list, {:share, name})

  defp perform(user, :revoke, %{list_id: list, member: name}),
    do: Tasks.edit(user, list, {:revoke, name})

  defp perform(_, _, _), do: {:error, "Invalid request."}
end
