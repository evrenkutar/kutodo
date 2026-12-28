defmodule KuToDoWeb.InstallGuide do
  use Hologram.Component

  def template do
    ~HOLO"""
    <details class="install-guide border-t border-stone-200 pt-2 text-sm text-muted">
      <summary class="cursor-pointer rounded-xl py-3 text-center font-semibold text-pine">Install on iPhone</summary>
      <ol class="list-decimal space-y-2 pl-5">
        <li>In Safari, tap <strong>Share</strong> <svg class="inline-block align-text-bottom" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 15V2m-4 4 4-4 4 4M7 10H4v12h16V10h-3" /></svg>. You may need to open the page menu first.</li>
        <li>Tap <strong>Add to Home Screen</strong>. If missing, scroll down to <strong>Edit Actions</strong> to add it.</li>
        <li>Turn on <strong>Open as Web App</strong> if shown, then tap <strong>Add</strong>.</li>
      </ol>
    </details>
    """
  end
end
