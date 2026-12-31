defmodule KuToDo.NoticeCheck do
  @moduledoc false
  @fields ~w(KUTODO_OPERATOR KUTODO_CONTACT KUTODO_SERVICE_DETAILS)
  @pages ~w(/privacy /terms)
  @texts ~w(/fonts/Nunito-OFL.txt /licenses/dependencies.txt)

  def run!(get, settings) do
    expected =
      for field <- @fields do
        value = Map.get(settings, field) || ""
        if String.trim(value) == "", do: raise("Missing #{field}")
        {field, Phoenix.HTML.Safe.to_iodata(value) |> IO.iodata_to_binary()}
      end

    login = get.("/")

    for path <- @pages ++ @texts do
      unless login =~ ~s(href="#{path}"), do: raise("Missing signed-out link: #{path}")
      body = get.(path)

      if path in @pages do
        # Only check server-rendered content, not values serialized into hydration scripts.
        case Regex.run(~r/<main\b[^>]*>(.*?)<\/main>/s, body) do
          [_, main] ->
            for {field, text} <- expected do
              unless main =~ text, do: raise("#{path}: missing or outdated #{field}")
            end

          nil ->
            raise "#{path}: missing notice content"
        end
      else
        unless body == File.read!("priv/static" <> path), do: raise("#{path}: release mismatch")
      end
    end

    :ok
  end
end
