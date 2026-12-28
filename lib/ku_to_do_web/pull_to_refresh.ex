defmodule KuToDoWeb.PullToRefresh do
  use Hologram.JS

  @threshold 88

  # Listen to touch events directly so pulling doesn't re-render the list on every move.
  def install do
    if JS.get(:navigator, :maxTouchPoints) > 0 do
      JS.call(:document, :addEventListener, ["touchstart", &start/1, %{passive: true}])
    end
  end

  defp start(event) do
    touches = JS.get(event, :touches)
    target = JS.get(event, :target)

    if JS.get(touches, :length) == 1 and JS.get(:window, :scrollY) <= 0 and
         JS.get(JS.get(:window, :visualViewport), :scale) == 1 and
         is_nil(JS.call(target, :closest, ["input, textarea, select, aside, dialog"])) and
         is_nil(
           JS.call(:document, :querySelector, [
             "dialog[open], .backdrop, .settings, .auth, main input[name=title]:not(:placeholder-shown)"
           ])
         ) do
      track(JS.call(touches, :item, [0]))
    end
  end

  defp track(origin) do
    hint = JS.element(:refresh_hint)
    controller = JS.new(:AbortController, [])
    opts = %{signal: JS.get(controller, :signal), passive: false}

    cancel = fn ->
      JS.call(controller, :abort, [])
      JS.set(hint, :textContent, "")
    end

    move = fn event ->
      touch = JS.get(event, :touches) |> JS.call(:item, [0])
      dy = JS.get(touch, :clientY) - JS.get(origin, :clientY)
      dx = abs(JS.get(touch, :clientX) - JS.get(origin, :clientX))

      cond do
        dy < 0 or dx > dy or JS.get(:window, :scrollY) > 0 ->
          cancel.()

        dy < 8 ->
          # Preserve the browser's click for a tap with slight finger movement.
          :ok

        true ->
          if JS.get(event, :cancelable), do: JS.call(event, :preventDefault, [])

          JS.set(
            hint,
            :textContent,
            if(dy >= @threshold, do: "Release to refresh", else: "Pull to refresh")
          )
      end
    end

    finish = fn event ->
      touch = JS.get(event, :changedTouches) |> JS.call(:item, [0])
      cancel.()

      if JS.get(touch, :clientY) - JS.get(origin, :clientY) >= @threshold do
        JS.set(hint, :textContent, "Refreshing…")
        JS.call(:location, :reload, [])
      end
    end

    JS.call(:document, :addEventListener, ["touchmove", move, opts])
    JS.call(:document, :addEventListener, ["touchend", finish, opts])
    JS.call(:document, :addEventListener, ["touchcancel", cancel, opts])
    JS.call(:document, :addEventListener, ["touchstart", cancel, opts])
  end
end
