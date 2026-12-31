# Run after mix deps.get --check-locked. Only read package metadata, not package code.
lock = File.read!("mix.lock")

entries =
  Regex.scan(~r/^  "([\w-]+)": \{:hex, :[\w-]+, "([^"]+)", .*"hexpm", "([a-f0-9]{64})"\}/m, lock)

if entries == [] or length(entries) != length(Regex.scan(~r/^  "/m, lock)),
  do: raise("Unhandled lock entry")

# These Hex releases omit a standalone license. Recheck each new release.
apache_sources = %{
  {"db_connection", "2.10.3"} => :readme,
  {"ecto", "3.15.0"} => :readme,
  {"ecto_sql", "3.15.0"} => :readme,
  {"elixir_make", "0.10.1"} => :readme,
  {"file_system", "1.1.1"} => "https://github.com/falood/file_system/blob/v1.1.1/LICENSE",
  {"postgrex", "0.23.1"} => :readme
}

apache = "deps/cc_precompiler/LICENSE"

packages =
  for [_, name, version, checksum] <- entries do
    dir = "deps/#{name}"
    {:ok, terms} = :file.consult(String.to_charlist("#{dir}/hex_metadata.config"))
    meta = Map.new(terms)
    ^version = Map.fetch!(meta, "version")
    ^name = Map.fetch!(meta, "name")
    licenses = Map.fetch!(meta, "licenses")
    if licenses == [], do: raise("Review missing license for #{name}")

    files =
      for path <- Path.wildcard("#{dir}/**/*"),
          Path.basename(path) =~ ~r/^(licen[cs]e|notice|copying)([.-]|$)/i,
          File.regular?(path),
          do: path

    component = %{
      type: "library",
      name: name,
      version: version,
      purl: "pkg:hex/#{name}@#{version}",
      hashes: [%{alg: "SHA-256", content: checksum}],
      licenses: Enum.map(licenses, &%{license: %{name: &1}})
    }

    texts = for path <- files, do: {path, File.read!(path)}

    {status, notices} =
      case {texts, licenses, apache_sources[{name, version}]} do
        {[], ["Apache-2.0"], source} when source != nil ->
          notice =
            if source == :readme do
              path = "#{dir}/README.md"
              [_, section] = String.split(File.read!(path), "\n## License\n")
              {"#{path} (License)", section}
            else
              {"#{name} #{version}", "Upstream license: #{source}\n"}
            end

          {"shared text: #{apache}", [notice]}

        {[], _, _} ->
          {"upstream review required", []}

        _ ->
          {"bundled text", texts}
      end

    {component, notices, Enum.join(licenses, ", "), status}
  end

# The shared reference must point to the reviewed, complete text in this report.
{^apache, text} = packages |> Enum.flat_map(&elem(&1, 1)) |> List.keyfind(apache, 0)

unless :crypto.hash(:sha256, text) |> Base.encode16(case: :lower) ==
         "c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4",
       do: raise("Review shared Apache-2.0 license")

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
  for {component, _, license, status} <- packages do
    source = "https://hex.pm/packages/#{component.name}/#{component.version}"
    "#{component.name} #{component.version} | #{license} | #{status} | #{source}\n"
  end

notices =
  for {_, texts, _, _} <- packages, {path, text} <- texts, do: ["\n--- #{path} ---\n", text]

argon_header = "deps/argon2_elixir/argon2/include/argon2.h"
["/*" <> notice, _] = String.split(File.read!(argon_header), "*/", parts: 2)

report = [
  "KuToDo | Hex dependency declarations (including build dependencies)\n",
  summary,
  "\nNunito\n",
  File.read!("priv/static/fonts/Nunito-OFL.txt"),
  notices,
  "\n--- #{argon_header} (reference implementation, Apache-2.0 text: #{apache}) ---\n/*",
  notice,
  "*/\n"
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
