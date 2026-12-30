# Run after mix deps.get --check-locked. Only read package metadata, not package code.
lock = File.read!("mix.lock")

entries =
  Regex.scan(~r/^  "([\w-]+)": \{:hex, :[\w-]+, "([^"]+)", .*"hexpm", "([a-f0-9]{64})"\}/m, lock)

if entries == [] or length(entries) != length(Regex.scan(~r/^  "/m, lock)),
  do: raise("Unhandled lock entry")

packages =
  for [_, name, version, checksum] <- entries do
    dir = "deps/#{name}"
    {:ok, terms} = :file.consult(String.to_charlist("#{dir}/hex_metadata.config"))
    meta = Map.new(terms)
    ^version = Map.fetch!(meta, "version")
    ^name = Map.fetch!(meta, "name")
    licenses = Map.fetch!(meta, "licenses")
    if licenses == [], do: raise("Review missing license for #{name}")
    files = Path.wildcard("#{dir}/{LICENSE*,NOTICE*,COPYING*}") |> Enum.filter(&File.regular?/1)

    component = %{
      type: "library",
      name: name,
      version: version,
      purl: "pkg:hex/#{name}@#{version}",
      hashes: [%{alg: "SHA-256", content: checksum}],
      licenses: Enum.map(licenses, &%{license: %{name: &1}})
    }

    {component, files, Enum.join(licenses, ", ")}
  end

{tracked, 0} =
  System.cmd("git", ~w(ls-files -z -- ios/KuToDo/Assets.xcassets ios/KuToDo/Fonts priv/static))

assets =
  tracked
  |> String.split("\0", trim: true)
  |> Enum.filter(&String.ends_with?(&1, ~w(.png .svg .ico .ttf .js)))
  |> Enum.sort()

for file <- ~w(Nunito.ttf Nunito-OFL.txt) do
  unless File.read!("priv/static/fonts/#{file}") == File.read!("ios/KuToDo/Fonts/#{file}"),
    do: raise("Font mismatch: #{file}")
end

files =
  for path <- assets do
    sha = :crypto.hash(:sha256, File.read!(path)) |> Base.encode16(case: :lower)
    %{type: "file", name: path, hashes: [%{alg: "SHA-256", content: sha}]}
  end

bom = %{
  bomFormat: "CycloneDX",
  specVersion: "1.5",
  version: 1,
  components: Enum.map(packages, &elem(&1, 0)) ++ files
}

summary =
  for {component, texts, license} <- packages do
    source = "https://hex.pm/packages/#{component.name}/#{component.version}"
    status = if texts == [], do: "upstream review required", else: "bundled text"
    "#{component.name} #{component.version} | #{license} | #{status} | #{source}\n"
  end

notices =
  for {_, texts, _} <- packages, path <- texts, do: ["\n--- #{path} ---\n", File.read!(path)]

report = [
  "KuToDo | Hex dependency declarations (including build dependencies)\n",
  summary,
  "\nNunito\n",
  File.read!("priv/static/fonts/Nunito-OFL.txt"),
  notices
]

report =
  report |> IO.iodata_to_binary() |> String.replace(~r/[ \t\r]+$/m, "") |> String.trim_trailing()

File.mkdir_p!("priv/static/licenses")

for {path, data} <- [
      {"priv/static/licenses/dependencies.txt", [report, "\n"]},
      {"priv/static/licenses/sbom.cdx.json", [JSON.encode!(bom), "\n"]}
    ] do
  if System.argv() == ["--check"] do
    unless File.read!(path) == IO.iodata_to_binary(data),
      do: raise("Review and regenerate #{path}")
  else
    File.write!(path, data)
  end
end

IO.puts("#{length(packages)} packages, #{length(files)} assets")
