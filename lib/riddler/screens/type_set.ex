defmodule Riddler.Screens.TypeSet do
  @moduledoc """
  A host's own element types, in a set the host writes and passes.

  The registry of element types is closed: `Riddler.Screens.Registry` knows
  the types this package ships, and no function adds one to it. A host that
  needs an element of its own - a library's preview of the card it is about
  to print, say - writes a kind, a module implementing `Riddler.Screens.Type`
  as each registry type does, and puts it in a set, a module implementing
  this behaviour. It then passes the set to each call that reads its
  documents:

    * `Riddler.Screens.Document.admit/2` and
      `Riddler.Screens.Document.validate/2`, and `Riddler.Screens.resolve/3`
      and `Riddler.Screens.resolve_screen/4`, under `:sets` in their keyword
      options;
    * `Riddler.Journey.present/3`, under `"sets"` in a screen status's
      options, beside the `"supports"` the client sent.

  The package knows a host's kind in a call because that call was passed its
  set, and in no other way: it reads no application configuration, no
  process and no global table for one. A call passed no set answers as it
  does without this module, so an element whose type is a kind is
  `document.unknown_type` to `validate/1`.

  ## What a set answers

    * `c:name/0` - its name, `<host>.<name>/<n>`: `<host>` and `<name>` each
      a lower-case letter followed by lower-case letters, digits and
      underscores, `<host>` not `riddler`, whose sets are the package's own,
      and `<n>`, the set's own version, an integer from 1. A client names
      the set by it in `"supports"`.
    * `c:types/0` - its kinds: a map from the type name a document spells, in
      the key shape, to the kind's module.
    * `c:schema/1` - for one of its type names, the JSON Schema fragment
      describing an element of that kind. Admission, validation, resolution
      and presenting read the kind's module, never its fragment.

  ## What a kind is

  A kind is an element type of a version 1 and of a version 2 document
  alike, admitted with the fields its module's `fields/0` names. The key,
  the condition, the templates and the duplicate check are done for it as
  for any element, so a field of a kind named as one of the package's
  template fields (`label`, `text`, `title` and the rest) is a template. A
  kind is a leaf: it holds no `elements`, and a field it names under that
  name is not read. It is never transparent: a client whose sets do not
  hold it is refused the screen rather than handed what it would hold. It
  is not a question and not a button: it asks the visitor nothing, takes no
  `checks`, and raises no outcome, so a `required` or a `format` its module
  names is not one of its fields either, and response validation never
  reads a response for it.

  ## A set the call cannot read

  A set is the host's code, passed beside its data, so a set the call cannot
  read raises `ArgumentError` naming it: a module that does not answer
  `c:name/0` with a name of the shape above, or `c:types/0` with a map from
  names in the key shape to modules; a set whose owner is `riddler`; a set
  naming a type the registry knows; and two sets passed to one call that
  share a name or a type name. No document, context or response a visitor
  can produce makes a call raise.

  ## Example

  Patron registration: the library shows a new patron a preview of the card
  it is about to print.

      defmodule Library.Kinds do
        @behaviour Riddler.Screens.TypeSet

        @impl true
        def name, do: "library.kinds/1"

        @impl true
        def types, do: %{"card_preview" => Library.Kinds.CardPreview}

        @impl true
        def schema("card_preview") do
          %{
            "type" => "object",
            "required" => ["type", "key", "label"],
            "properties" => %{
              "type" => %{"const" => "card_preview"},
              "key" => %{"type" => "string"},
              "label" => %{"type" => "string"}
            }
          }
        end
      end

      defmodule Library.Kinds.CardPreview do
        @behaviour Riddler.Screens.Type

        @impl true
        def fields, do: %{required: [:label], optional: []}

        @impl true
        def validate(_element), do: []
      end

  A document showing a `card_preview` is admitted and validated with
  `sets: [Library.Kinds]`, and is `document.unknown_type` on that element
  with no set.
  """

  alias Riddler.Screens.Registry

  @doc """
  The set's name, `<host>.<name>/<n>`.
  """
  @callback name() :: String.t()

  @doc """
  The set's kinds: the type name a document spells, to the kind's module.
  """
  @callback types() :: %{String.t() => module()}

  @doc """
  The JSON Schema fragment describing an element of the kind `type` names.
  """
  @callback schema(type :: String.t()) :: map()

  # A set's name: an owner and a name, each in the key shape, and the set's
  # own version, an integer from 1.
  @name_shape ~r/\A[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*\/[1-9][0-9]*\z/

  # A type name a set may give a kind: the key shape a document spells a
  # type in.
  @type_shape ~r/\A[a-z][a-z0-9_]*\z/

  # The owner of the package's own sets, which no host's set takes.
  @core_owner "riddler"

  @typep read :: %{names: %{String.t() => [String.t()]}, kinds: %{String.t() => module()}}

  # The kinds of the sets passed to one call, read once: each set's name to
  # the type names it holds, and each type name to its kind's module. Two
  # empty maps where no set was passed. No part of the package's surface.
  @doc false
  @spec read!(term()) :: read()
  def read!(sets) when is_list(sets) do
    Enum.reduce(sets, %{names: %{}, kinds: %{}}, &add!/2)
  end

  def read!(sets) do
    raise ArgumentError, "the sets passed are a list of set modules, not #{inspect(sets)}"
  end

  # The sets under `:sets` in a call's keyword options, read as `read!/1`
  # reads them; options with no `:sets` pass no set. No part of the
  # package's surface.
  @doc false
  @spec from_opts!(keyword()) :: read()
  def from_opts!(opts) when is_list(opts), do: opts |> Keyword.get(:sets, []) |> read!()

  def from_opts!(opts) do
    raise ArgumentError, "the options passed are a keyword list, not #{inspect(opts)}"
  end

  defp add!(set, %{names: names, kinds: kinds}) do
    name = name!(set)
    types = types!(set)

    if Map.has_key?(names, name) do
      raise ArgumentError,
            "the set #{inspect(set)} is named #{inspect(name)}, as another set passed to the same call is"
    end

    Enum.each(types, fn {type, _module} ->
      if Map.has_key?(kinds, type) do
        raise ArgumentError,
              "the set #{inspect(set)} names the type #{inspect(type)}, as another set passed to the same call does"
      end
    end)

    %{
      names: Map.put(names, name, types |> Map.keys() |> Enum.sort()),
      kinds: Map.merge(kinds, types)
    }
  end

  defp name!(set) do
    name = answer!(set, :name)

    cond do
      not (is_binary(name) and Regex.match?(@name_shape, name)) ->
        raise ArgumentError,
              "the set #{inspect(set)} is named #{inspect(name)}, which is not of the shape <host>.<name>/<n>"

      owner(name) == @core_owner ->
        raise ArgumentError,
              "the set #{inspect(set)} is named #{inspect(name)}, and the sets owned by riddler are the package's own"

      true ->
        name
    end
  end

  defp owner(name), do: name |> String.split(".", parts: 2) |> hd()

  defp types!(set) do
    types = answer!(set, :types)

    unless is_map(types) and not is_struct(types) do
      raise ArgumentError,
            "the set #{inspect(set)} answers types/0 with #{inspect(types)}, not a map of type names to modules"
    end

    Enum.each(types, fn {type, module} -> type!(set, type, module) end)
    types
  end

  defp type!(set, type, module) do
    cond do
      not (is_binary(type) and Regex.match?(@type_shape, type)) ->
        raise ArgumentError,
              "the set #{inspect(set)} names the type #{inspect(type)}, which is not in the shape a document spells a type in"

      not is_atom(module) or is_boolean(module) or is_nil(module) ->
        raise ArgumentError,
              "the set #{inspect(set)} gives the type #{inspect(type)} #{inspect(module)}, not a module"

      Registry.fetch(type) != :error ->
        raise ArgumentError,
              "the set #{inspect(set)} names the type #{inspect(type)}, which the registry already knows"

      true ->
        :ok
    end
  end

  defp answer!(set, callback) do
    if is_atom(set) and Code.ensure_loaded?(set) and function_exported?(set, callback, 0) do
      set |> apply(callback, [])
    else
      raise ArgumentError,
            "#{inspect(set)} is not a type set: it does not export #{callback}/0"
    end
  end

  # The type names a client's named sets hold among the sets passed: those
  # of each name that is a passed set's. A name no passed set has holds no
  # type here. No part of the package's surface.
  @doc false
  @spec named_types(read(), [String.t()]) :: [String.t()]
  def named_types(%{names: names}, supports),
    do: Enum.flat_map(supports, &Map.get(names, &1, []))
end
