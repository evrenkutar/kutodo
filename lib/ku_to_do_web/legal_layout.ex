defmodule KuToDoWeb.LegalLayout do
  use Hologram.Component

  prop :title, :string, required: true
  state :operator, :string
  state :contact, :string
  state :details, :string

  def init(_props, component, _server) do
    put_state(component,
      operator: System.get_env("KUTODO_OPERATOR", ""),
      contact: System.get_env("KUTODO_CONTACT", ""),
      details: System.get_env("KUTODO_SERVICE_DETAILS", "")
    )
  end

  def template do
    ~HOLO"""
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{@title} | KuToDo</title>
        <link rel="stylesheet" href="/app.css" />
        <Hologram.UI.Runtime />
      </head>
      <body class="bg-paper font-sans text-ink">
        <main class="mx-auto max-w-2xl space-y-4 px-5 py-8 leading-relaxed">
          <a class="underline" href="/">Back to KuToDo</a>
          <h1 class="text-2xl font-bold">{@title}</h1>
          <p>Version 1, 31 December 2026. Applies to the server you chose, which may be run independently of the developers.</p>
          {%if @operator != "" and @contact != ""}
            <p class="break-words">Operator: {@operator}. Contact: {@contact}</p>
          {%else}
            <p>This server has not published its operator details. Contact the person who provided your account before using it.</p>
          {/if}
          {%if @details != ""}<p class="whitespace-pre-wrap break-words">{@details}</p>{/if}
          <slot />
          <KuToDoWeb.LegalLinks />
        </main>
      </body>
    </html>
    """
  end
end
