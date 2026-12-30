defmodule KuToDoWeb.LegalLinks do
  use Hologram.Component

  def template do
    ~HOLO"""
    <footer class="my-4 flex flex-wrap gap-4 text-sm underline">
      <a href="/privacy">Privacy and contact</a>
      <a href="/terms">Service terms</a>
      <a href="/fonts/Nunito-OFL.txt">Nunito license</a>
      <a href="/licenses/dependencies.txt">Dependency notices</a>
    </footer>
    """
  end
end
