defmodule KuToDoWeb.Layout do
  use Hologram.Component

  alias Hologram.UI.Runtime

  def template do
    ~HOLO"""
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>KuToDo</title>
        <link rel="icon" href="/favicon.svg" />
        <link rel="stylesheet" href="/app.css" />
        <Runtime />
      </head>
      <body class="min-h-screen bg-paper font-sans text-ink antialiased">
        <main class="mx-auto w-full max-w-2xl px-4 py-8 sm:px-8 sm:py-14"><slot /></main>
      </body>
    </html>
    """
  end
end
