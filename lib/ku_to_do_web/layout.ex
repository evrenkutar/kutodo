defmodule KuToDoWeb.Layout do
  use Hologram.Component

  alias Hologram.UI.Runtime

  def template do
    ~HOLO"""
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
        <meta name="theme-color" content="#f5f5d5" />
        <meta name="mobile-web-app-capable" content="yes" />
        <meta name="apple-mobile-web-app-capable" content="yes" />
        <meta name="apple-mobile-web-app-title" content="KuToDo" />
        <title>KuToDo</title>
        <link rel="icon" href="/favicon.ico" sizes="any" />
        <link rel="icon" href="/favicon.svg" type="image/svg+xml" />
        <link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon.png" />
        <link rel="manifest" href="/manifest.webmanifest" />
        <link rel="stylesheet" href="/app.css" />
        <script src="/storage.js"></script>
        <script src="/task-card.js"></script>
        <script defer src="/profile.js"></script>
        <script defer src="/import.js"></script>
        <Runtime />
      </head>
      <body class="min-h-screen bg-paper font-sans text-ink antialiased">
        <div class="mx-auto w-full max-w-5xl px-4 py-6 sm:px-8 sm:py-12 has-[.auth]:max-w-2xl"><slot /></div>
      </body>
    </html>
    """
  end
end
