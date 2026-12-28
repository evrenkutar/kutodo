defmodule KuToDoWeb.WebAppTest do
  use ExUnit.Case, async: true

  alias KuToDoWeb.Endpoint

  test "a fresh browser can fetch the standalone manifest and full-size icons" do
    manifest = get_asset("/manifest.webmanifest", "application/manifest+json") |> Jason.decode!()
    assert %{"start_url" => "/", "display" => "standalone", "icons" => icons} = manifest
    assert icons != []

    for %{"src" => path, "sizes" => sizes} <- icons do
      assert sizes == png_size(path)
    end

    assert png_size("/apple-touch-icon.png") == "180x180"
  end

  defp png_size(path) do
    <<137, "PNG\r\n", 26, 10, 13::32, "IHDR", width::32, height::32, _::binary>> =
      get_asset(path, "image/png")

    "#{width}x#{height}"
  end

  defp get_asset(path, type) do
    conn = Plug.Test.conn(:get, path) |> Endpoint.call(Endpoint.init([]))
    assert conn.status == 200
    assert [^type] = Plug.Conn.get_resp_header(conn, "content-type")
    conn.resp_body
  end
end
