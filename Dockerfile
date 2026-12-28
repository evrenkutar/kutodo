FROM hexpm/elixir:1.19.7-erlang-28.5.0.9-debian-bookworm-20261123 AS build

RUN apt-get update && apt-get install -y --no-install-recommends build-essential curl ca-certificates git \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV MIX_ENV=prod
RUN mix local.hex --force && mix local.rebar --force
COPY mix.exs mix.lock ./
RUN mix deps.get --only prod --check-locked
COPY config/config.exs config/
RUN mix deps.compile

# Cache the platform-specific tools before application changes invalidate the build.
RUN mkdir -p /app/_build \
    && curl -fL --retry 3 \
    https://github.com/tailwindlabs/tailwindcss/releases/download/v4.3.0/tailwindcss-linux-x64 \
    -o /app/_build/tailwind-linux-x64-4.3.0 \
    && chmod +x /app/_build/tailwind-linux-x64-4.3.0 \
    && mix run --no-start --no-compile -e 'Hologram.Compiler.Esbuild.install!(Hologram.Reflection.esbuild_dir())'

COPY lib lib
COPY priv priv
COPY assets assets
COPY config/runtime.exs config/
RUN mix assets.deploy && mix compile --warnings-as-errors && mix release

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates libstdc++6 libssl3 libncurses6 \
    && rm -rf /var/lib/apt/lists/* \
    && install -d -o nobody -g nogroup /app/data
WORKDIR /app
ENV LANG=C.UTF-8 BIND_ADDRESS=0.0.0.0 PORT=4000 DATABASE_PATH=/app/data/kutodo.db RELEASE_DISTRIBUTION=none
COPY --from=build --chown=nobody:nogroup /app/_build/prod/rel/kutodo ./
USER 65534:65534
EXPOSE 4000
CMD ["bin/kutodo", "start"]
