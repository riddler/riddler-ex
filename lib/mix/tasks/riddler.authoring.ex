defmodule Mix.Tasks.Riddler.Authoring do
  @shortdoc "Writes the authoring schema and the element instructions from the type registry"

  @moduledoc """
  Writes the authoring schema and the element instructions into
  `priv/authoring/`, or checks that the committed copies are the ones the
  element type registry gives. Given a host's type sets, writes or checks
  the same pair for each of them, in a directory the host names.

      mix riddler.authoring
      mix riddler.authoring --check
      mix riddler.authoring --set Library.Kinds --into priv/authoring
      mix riddler.authoring --set Library.Kinds --into priv/authoring --check

  A pair is two files, both from `Riddler.Screens.Registry` and each type's
  `fields/0`:

    * `screen-authoring.schema.json` - a JSON Schema an authoring tool
      validates a screen document against while it is being written. The
      element types are enumerated, each type takes exactly the fields the
      registry names for it and the fields every element shares, and a field
      this version does not read is refused. A document
      `Riddler.Screens.Document.validate/1` accepts, and that carries no field
      admission drops, validates against it.
      The transport schema, `priv/schemas/screen-document.schema.json`, is
      unchanged: there `type` stays an open string.
    * `screen-elements.md` - a short plain text per element type, for an
      author or an authoring tool: what the type is, and the fields it
      requires and takes.

  With no `--set`, the task writes this package's own pairs and refuses to
  run in any other project, where `priv/authoring/` would be that project's
  directory:

    * `priv/authoring/` - the pair for every type the registry knows, a
      version 1 document's and a version 2 document's.
    * `priv/authoring/riddler.screens/1/` and
      `priv/authoring/riddler.screens/2/` - the pair for each of the
      package's own type sets, enumerating that set's types alone:
      `riddler.screens/1` holds the types a version 1 document knows, and
      `riddler.screens/2` those and `group` and `row`.

  With `--set`, the task runs in the host's project and writes one pair per
  set under the directory `--into` names, in a directory named for the set:
  `--into priv/authoring` and a set named `library.kinds/1` write
  `priv/authoring/library.kinds/1/`. The pair enumerates the types the
  registry knows and the set's kinds, as admission passed that set admits
  them; each kind's schema is the fragment the set's `schema/1` gives for
  it, and each kind's text lists the fields its module names that admission
  reads, after the fragment's `description` where it has one. The fragment
  is written as the set gives it: a field it does not admit - one every
  element may carry, or the `weight` of a row's child - is refused by the
  schema though admission takes it, and a `$ref` in it resolves against the
  written schema's root. A set is a
  module implementing `Riddler.Screens.TypeSet`; a set the task cannot read
  raises `ArgumentError` naming it.

  Every file is generated and never edited by hand. What is written is
  byte-stable - keys sorted, two spaces of indent, one trailing newline - so
  writing again from an unchanged registry and unchanged sets writes the same
  bytes, and `--check` fails when a file differs from what this task would
  write. The task reads and writes files only; it calls nothing outside this
  package and the sets it is passed.

  ## Options

    * `--check` - writes nothing. Compares what would be written against what
      is there and exits 1 listing every file that is missing or differs.
    * `--set` - a host's type set module; may be given more than once. The
      task compiles the host's project first, so the set can be read.
    * `--into` - the directory a host's sets' pairs go under, relative to the
      project. Required with `--set` and taken with it alone; never a
      directory under this package's own `priv/`.
  """

  use Mix.Task

  alias Riddler.Screens.Authoring

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(argv) do
    {opts, [], []} =
      OptionParser.parse(argv, strict: [check: :boolean, set: :keep, into: :string])

    case {Keyword.get_values(opts, :set), opts[:into]} do
      {[], nil} -> run_package(opts)
      {[], _into} -> Mix.raise("--into names where a host's sets' files go; pass --set too.")
      {_sets, nil} -> Mix.raise("--set needs --into, the directory its files go under.")
      {sets, into} -> run_sets(sets, into, opts)
    end
  end

  defp run_package(opts) do
    unless Mix.Project.config()[:app] == :riddler do
      Mix.raise(
        "mix riddler.authoring writes into this repository's priv/authoring and runs only in it."
      )
    end

    files = Authoring.package_files()
    root = File.cwd!()

    if opts[:check],
      do:
        check(root, files, "priv/authoring carries what the element type registry gives.", """
        priv/authoring does not carry what the element type registry gives.
        Run `mix riddler.authoring` to rewrite it.
        """),
      else: emit(root, files)
  end

  defp run_sets(names, into, opts) do
    root = File.cwd!()
    dir = Path.expand(into, root)

    if inside?(dir, own_priv(root)) do
      Mix.raise(
        "--into #{into} is under this package's own priv/; name a directory of the host's."
      )
    end

    Mix.Task.run("compile", [])

    files = names |> Enum.map(&Module.concat([&1])) |> Authoring.set_files()

    if opts[:check],
      do:
        check(dir, files, "#{into} carries what the registry and the sets give.", """
        #{into} does not carry what the registry and the sets give.
        Run `mix riddler.authoring` with the same --set and --into, without --check, to rewrite it.
        """),
      else: emit(dir, files, into)
  end

  # This package's own priv/: the project's in this repository, and the
  # dependency's in a host's.
  defp own_priv(root) do
    if Mix.Project.config()[:app] == :riddler do
      Path.join(root, "priv")
    else
      case Map.fetch(Mix.Project.deps_paths(), :riddler) do
        {:ok, path} -> Path.join(path, "priv")
        :error -> nil
      end
    end
  end

  defp inside?(_dir, nil), do: false
  defp inside?(dir, priv), do: dir == priv or String.starts_with?(dir, priv <> "/")

  defp emit(root, files, prefix \\ nil) do
    written = Authoring.write(root, files)

    Enum.each(written, fn relative ->
      Mix.shell().info("wrote #{if prefix, do: Path.join(prefix, relative), else: relative}")
    end)

    :ok
  end

  defp check(root, files, ok, failed) do
    case Authoring.drift(root, files) do
      [] ->
        Mix.shell().info(ok)
        :ok

      drift ->
        Mix.raise("""
        #{failed}
        #{Enum.map_join(drift, "\n", fn {relative, reason} -> "  #{reason}: #{relative}" end)}
        """)
    end
  end
end
