Code.require_file("../scripts/notice_check.exs", __DIR__)

defmodule KuToDo.NoticeCheckTest do
  use ExUnit.Case, async: true
  alias KuToDo.NoticeCheck

  @settings %{
    "KUTODO_OPERATOR" => "A & B",
    "KUTODO_CONTACT" => "contact@example.org",
    "KUTODO_SERVICE_DETAILS" => "Invite only"
  }

  defp get("/") do
    for path <- ~w(/privacy /terms /fonts/Nunito-OFL.txt /licenses/dependencies.txt),
        into: "",
        do: ~s(<a href="#{path}">Link</a>)
  end

  defp get(path) when path in ["/privacy", "/terms"] do
    "<main><p>Operator: A &amp; B. Contact: contact@example.org</p><p>Invite only</p></main>"
  end

  defp get(path), do: File.read!("priv/static" <> path)

  test "verifies escaped public settings and shipped license files" do
    assert :ok = NoticeCheck.run!(&get/1, @settings)
  end

  test "rejects an incomplete environment before requesting pages" do
    assert_raise RuntimeError, ~r/KUTODO_CONTACT/, fn ->
      NoticeCheck.run!(fn _ -> flunk() end, %{@settings | "KUTODO_CONTACT" => "  "})
    end
  end

  test "a configured privacy page does not mask an unconfigured terms page" do
    fetch = fn
      "/terms" -> "<main>Unconfigured</main><script>" <> get("/terms") <> "</script>"
      path -> get(path)
    end

    assert_raise RuntimeError, ~r{/terms}, fn -> NoticeCheck.run!(fetch, @settings) end
  end

  test "rejects a different deployed license inventory" do
    fetch = fn
      "/licenses/dependencies.txt" -> "old build"
      path -> get(path)
    end

    assert_raise RuntimeError, ~r/release mismatch/, fn -> NoticeCheck.run!(fetch, @settings) end
  end
end
