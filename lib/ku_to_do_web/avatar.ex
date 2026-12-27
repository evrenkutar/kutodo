defmodule KuToDoWeb.Avatar do
  use Hologram.Component

  prop :username, :string
  prop :picture, :string

  def template do
    ~HOLO"""
    {%if @picture == ""}
      <span class="avatar" aria-hidden="true">{String.first(@username)}</span>
    {%else}
      <img class="avatar" alt="" src={"/pictures/" <> @picture} width="32" height="32" />
    {/if}
    """
  end
end
