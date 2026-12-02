defmodule Riddler.Screens.Authoring do
  @moduledoc false

  # The authoring schema and the element instructions, both built from the
  # type registry: what `mix riddler.authoring` writes into `priv/authoring/`,
  # and what the suite compares the committed files against.
  #
  # The screen document schema in `priv/schemas/` is the transport contract:
  # `type` is an open string there, so a document carrying a type a validator
  # is older than still travels. The authoring schema is the other use - a
  # schema an authoring tool validates against while a document is being
  # written. It enumerates the types the registry knows and, for each, the
  # fields the type's `fields/0` names, the fields every element shares and
  # nothing else, so a field this version does not read is refused rather than
  # dropped. A document that `Riddler.Screens.Document.validate/1` accepts,
  # and that carries no field admission drops, validates against it. The
  # value rules a schema cannot state - a condition that parses, a template in
  # the subset, a key used once - stay findings `validate/1` raises.
  #
  # The key and check-code patterns are the runtime's own regex sources, each
  # ending in `$`. A validator with PCRE semantics, as this suite uses, reads
  # them as `validate/1` does; an ECMA-262 validator also refuses a key or a
  # code ending in a line break, which `validate/1` admits. An authored
  # option's `value` takes the key pattern too, and there the difference runs
  # the other way: `validate/1` reads a value anchored with `\A` and `\z` and
  # refuses one ending in a line break, which a PCRE validator admits against
  # this schema.
  #
  # The instructions are a short plain text per type: the sentence below, kept
  # here beside the registry rather than in the written file, and the type's
  # fields as the registry names them. Nothing here calls anything outside this
  # package; both files are text an author or a tool reads.
  #
  # The pair is written once more per set of element types. Each of the
  # package's own sets, `riddler.screens/1` and `riddler.screens/2`, has a
  # pair under `priv/authoring/<set>/`, its schema enumerating the set's
  # types alone. A host's set has a pair the host asks for, written where the
  # host says and never into this package: its schema enumerates the types
  # the registry knows and the set's kinds, each kind described by the
  # fragment the set's `schema/1` gives for it, as admission passed that set
  # admits them; its instructions list each kind's fields as admission reads
  # them, with the fragment's `description` as the kind's sentence where the
  # fragment has one. The pair with no set named, at the top of
  # `priv/authoring/`, is unchanged.
  #
  # No part of the package's surface.

  alias Riddler.Corpus
  alias Riddler.Screens.Checks
  alias Riddler.Screens.Document
  alias Riddler.Screens.Registry
  alias Riddler.Screens.Type.Row
  alias Riddler.Screens.Type.SecretQuestion
  alias Riddler.Screens.TypeSet

  @schema_file "screen-authoring.schema.json"
  @instructions_file "screen-elements.md"
  @schema_path "priv/authoring/" <> @schema_file
  @instructions_path "priv/authoring/" <> @instructions_file

  # One sentence per type, in plain words. A type the registry gains without
  # a sentence here stops the task and turns the suite red, so the written
  # instructions never leave a type out.
  @sentences %{
    "boolean_question" =>
      "A question a visitor answers yes or no, shown as a lone checkbox or toggle.",
    "button" => "A control a visitor presses; its outcome names what the press raises.",
    "choice_question" =>
      "A question a visitor answers by picking one or many of its options, written as answer_options or read from context with answer_options_from, one of the two.",
    "divider" => "A rule between the elements before it and the elements after it.",
    "group" =>
      "A container that survives resolution: a titled, vertical run of elements, its style a hint such as card or plain; a version 2 document only.",
    "heading" => "A section title: a level from 1 to 6 and the text of the heading.",
    "image" => "A picture, and the alt text a visitor who cannot see it is told.",
    "link" => "A place a visitor may go from the screen, and the label that names it.",
    "row" =>
      "A container that survives resolution: its elements side by side where there is room, placed by align and justify; it holds no row, and its children may carry a weight; a version 2 document only.",
    "secret_question" =>
      "A question whose response is a secret the visitor types, such as a PIN; it never carries a default or a prefill.",
    "text" => "A block of authored prose.",
    "text_question" =>
      "A question a visitor answers with a line of text, optionally held to a format.",
    "variant" =>
      "A container that shows the first of its candidates whose condition holds, and nothing else."
  }

  # The fields every element may carry whatever its type: `type` and `key`,
  # which every element carries, and the condition and the accessible label
  # and description. `checks` is a question's alone.
  @shared_required [:type, :key]
  @shared_optional [:condition, :accessible_label, :accessible_description]

  # A field any element of a version 2 document may carry, whatever its type:
  # `validate/1` admits it on a row's child alone, which is where the element
  # sits and so nothing a schema of one element can state. A set without
  # `row` has no row's child, and its schema names no `weight`.
  @version_two_optional [:weight]

  # A field a type names only to refuse it: a secret question's initial
  # values are admitted so that `validate/1` can name them, and a document it
  # accepts never carries one.
  @refused_fields %{"secret_question" => SecretQuestion.initial_values()}

  # A required field a type also accepts in another form: a choice question
  # carries `answer_options` or `answer_options_from`, exactly one, as
  # `validate/1` holds it.
  @alternatives %{"choice_question" => %{answer_options: :answer_options_from}}

  # The key a version spells a container's candidates under, and a screen's
  # elements. The registry names the field `elements`; a version 1 document
  # spells it `nodes`.
  @spellings %{1 => "nodes", 2 => "elements"}

  # The package's own sets of element types, by name, derived from the
  # registry as presenting derives them: the first the types a version 1
  # document knows, the second those and the two containers.
  @core_sets %{
    "riddler.screens/1" => Registry.types(1),
    "riddler.screens/2" => Registry.types(2)
  }

  # The fields a kind's module may name that admission does not read for a
  # kind: a kind is a leaf and asks the visitor nothing.
  @not_a_kinds_fields [:elements, :required, :format]

  # What one written pair describes: no set, one of the package's own sets,
  # or a host's set, with the types a document of each version may carry and
  # the host's kinds, each its module and its fragment.
  @typep spec :: %{
           set: nil | {:core | :host, String.t()},
           types: %{pos_integer() => [String.t()]},
           kinds: %{String.t() => {module(), map()}}
         }

  @doc false
  @spec paths() :: [String.t()]
  def paths, do: [@schema_path, @instructions_path]

  @doc false
  @spec files() :: [{String.t(), String.t()}]
  def files, do: pair(no_set(), "priv/authoring")

  # Every file this package carries under `priv/authoring/`: the pair with no
  # set named and a pair for each of its own sets.
  @doc false
  @spec package_files() :: [{String.t(), String.t()}]
  def package_files do
    files() ++
      Enum.flat_map(core_sets(), fn name ->
        pair(core(name), Path.join("priv/authoring", name))
      end)
  end

  # The names of the package's own sets, sorted.
  @doc false
  @spec core_sets() :: [String.t()]
  def core_sets, do: @core_sets |> Map.keys() |> Enum.sort()

  # The pair for each of a host's sets, under `<set name>/` relative to the
  # directory the host names. Raises `ArgumentError`, naming the set, for a
  # set `Riddler.Screens.TypeSet` cannot read, for one that does not export
  # `schema/1`, and for one whose `schema/1` does not answer a map for each
  # of its types.
  @doc false
  @spec set_files([module()]) :: [{String.t(), String.t()}]
  def set_files(sets) do
    TypeSet.read!(sets)
    Enum.flat_map(sets, fn set -> pair(host(set), set.name()) end)
  end

  @doc false
  @spec sentences() :: %{String.t() => String.t()}
  def sentences, do: @sentences

  @doc """
  The files under `root` that differ from what `files/0` writes, as
  `{relative path, :missing | :differs}`. An empty list is no drift.
  """
  @spec drift(String.t()) :: [{String.t(), :missing | :differs}]
  def drift(root), do: drift(root, files())

  @doc """
  The files of `files` that differ under `root`, as `drift/1` answers.
  """
  @spec drift(String.t(), [{String.t(), String.t()}]) :: [{String.t(), :missing | :differs}]
  def drift(root, files) do
    for {relative, contents} <- files,
        reason = compare(Path.join(root, relative), contents),
        do: {relative, reason}
  end

  defp compare(path, contents) do
    case File.read(path) do
      {:ok, ^contents} -> nil
      {:ok, _other} -> :differs
      {:error, _reason} -> :missing
    end
  end

  @doc false
  @spec write(String.t()) :: [String.t()]
  def write(root), do: write(root, files())

  @doc false
  @spec write(String.t(), [{String.t(), String.t()}]) :: [String.t()]
  def write(root, files) do
    for {relative, contents} <- files do
      path = Path.join(root, relative)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, contents)
      relative
    end
  end

  defp pair(spec, dir) do
    [
      {Path.join(dir, @schema_file), Corpus.canonical(schema(spec))},
      {Path.join(dir, @instructions_file), instructions(spec)}
    ]
  end

  # -- what a pair describes ---------------------------------------------------

  defp no_set, do: %{set: nil, types: versions(& &1), kinds: %{}}

  defp core(name) do
    held = Map.fetch!(@core_sets, name)

    %{
      set: {:core, name},
      types: versions(&Enum.filter(&1, fn type -> type in held end)),
      kinds: %{}
    }
  end

  defp host(set) do
    unless Code.ensure_loaded?(set) and function_exported?(set, :schema, 1) do
      raise ArgumentError, "#{inspect(set)} is not a type set: it does not export schema/1"
    end

    kinds = Map.new(set.types(), fn {type, module} -> {type, {module, fragment!(set, type)}} end)
    names = Map.keys(kinds)

    %{
      set: {:host, set.name()},
      types: versions(&Enum.sort(&1 ++ names)),
      kinds: kinds
    }
  end

  defp fragment!(set, type) do
    fragment =
      try do
        set.schema(type)
      rescue
        FunctionClauseError ->
          reraise ArgumentError,
                  "the set #{inspect(set)} answers no schema(#{inspect(type)}) for its own type",
                  __STACKTRACE__
      end

    case fragment do
      fragment when is_map(fragment) and not is_struct(fragment) ->
        fragment

      other ->
        raise ArgumentError,
              "the set #{inspect(set)} answers schema(#{inspect(type)}) with #{inspect(other)}, not a JSON Schema fragment"
    end
  end

  defp versions(fun),
    do: Map.new(@spellings, fn {version, _} -> {version, fun.(Registry.types(version))} end)

  defp all_types(%{types: types}),
    do: types |> Map.values() |> List.flatten() |> Enum.uniq() |> Enum.sort()

  # -- the fields a type takes -------------------------------------------------

  @doc false
  @spec fields(String.t()) :: %{required: [atom()], optional: [atom()]}
  def fields(type) do
    {:ok, module} = Registry.fetch(type)
    %{required: required, optional: optional} = module.fields()
    refused = Map.get(@refused_fields, type, [])
    checks = if type in Checks.question_types(), do: [:checks], else: []

    %{
      required: Enum.uniq(@shared_required ++ required),
      optional: Enum.uniq(@shared_optional ++ checks ++ (optional -- refused)) -- required
    }
  end

  # A kind's fields as admission reads them: the shared ones, and its
  # module's less those a kind never carries.
  defp kind_fields(module) do
    %{required: required, optional: optional} = module.fields()
    required = required -- @not_a_kinds_fields

    %{
      required: Enum.uniq(@shared_required ++ required),
      optional: Enum.uniq(@shared_optional ++ (optional -- @not_a_kinds_fields)) -- required
    }
  end

  defp sentence!(type) do
    case Map.fetch(@sentences, type) do
      {:ok, sentence} ->
        sentence

      :error ->
        raise ArgumentError,
              "the element type #{inspect(type)} has no instruction sentence; add one to #{inspect(__MODULE__)}"
    end
  end

  # -- the schema --------------------------------------------------------------

  @doc false
  @spec schema() :: map()
  def schema, do: schema(no_set())

  @spec schema(spec()) :: map()
  defp schema(spec) do
    spec |> all_types() |> Enum.reject(&Map.has_key?(spec.kinds, &1)) |> Enum.each(&sentence!/1)

    %{
      "$schema" => "http://json-schema.org/draft-07/schema#",
      "title" => title(spec),
      "description" => description(spec),
      "type" => "object",
      "required" => ["screens"],
      "additionalProperties" => false,
      "properties" => %{
        "id" => %{"type" => "string", "description" => "The name of the document."},
        "kind" => %{
          "enum" => ["screens"],
          "description" => "The content kind; absent means screens."
        },
        "metadata" => %{
          "type" => "object",
          "description" => "An open map a host keeps beside the vocabulary."
        },
        "schema_version" => %{
          "enum" => Map.keys(@spellings),
          "description" => "1 or 2, and absent means 1."
        },
        "screens" => %{"type" => "array"}
      },
      "allOf" => [
        %{
          "if" => %{
            "required" => ["schema_version"],
            "properties" => %{"schema_version" => %{"const" => 2}}
          },
          "then" => %{"properties" => %{"screens" => %{"items" => ref("screen_version_2")}}},
          "else" => %{"properties" => %{"screens" => %{"items" => ref("screen_version_1")}}}
        }
      ],
      "definitions" =>
        Enum.reduce(@spellings, %{"check" => check()}, fn {version, _children}, acc ->
          acc
          |> Map.put("screen_version_#{version}", screen(version))
          |> Map.put(
            "element_version_#{version}",
            element(version, Map.fetch!(spec.types, version), spec)
          )
        end)
    }
  end

  defp title(%{set: nil}), do: "Screen document for authoring"
  defp title(%{set: {_owner, name}}), do: "Screen document for authoring, #{name}"

  defp description(%{set: nil}) do
    "Generated by mix riddler.authoring from the element type registry; never edited by hand. " <>
      "The schema an authoring tool validates a screen document against while it is written: the element types are enumerated, " <>
      "each type takes exactly the fields the registry names for it and the fields every element shares, and a field this version does not read is refused. " <>
      "The transport schema, screen-document.schema.json, stays the contract for carrying a document, with type an open string. " <>
      "A document the runtime accepts with no finding, and carrying no field it drops, validates here; what a schema cannot state - a condition that parses, a template in the subset, a key used once in the document - stays a finding the runtime raises. " <>
      "A version 2 document spells a screen's and a container's children elements, and a version 1 document, or one declaring no version, spells them nodes. The containers group and row, and the weight a row's child carries, are a version 2 document's only."
  end

  defp description(%{set: {:core, name}} = spec) do
    "Generated by mix riddler.authoring from the element type registry; never edited by hand. " <>
      "The schema an authoring tool validates a screen document against while it is written for a client that supports the set #{name}: " <>
      "the element types are the set's, enumerated, each type takes exactly the fields the registry names for it and the fields every element shares, and a field this version does not read is refused. " <>
      "The transport schema, screen-document.schema.json, stays the contract for carrying a document, with type an open string. " <>
      "A document the runtime accepts with no finding, showing only the set's types, and carrying no field it drops, validates here; what a schema cannot state - a condition that parses, a template in the subset, a key used once in the document - stays a finding the runtime raises. " <>
      "A version 2 document spells a screen's and a container's children elements, and a version 1 document, or one declaring no version, spells them nodes. " <>
      containers(spec)
  end

  defp description(%{set: {:host, name}} = spec) do
    "Generated by mix riddler.authoring from the element type registry and the type set #{name}; never edited by hand. " <>
      "The schema an authoring tool validates a screen document against while it is written to be admitted with the set #{name}: " <>
      "the element types are the registry's and the set's kinds, enumerated; each of the registry's types takes exactly the fields the registry names for it and the fields every element shares, and a field this version does not read is refused; " <>
      "each kind is described by the fragment the set's schema/1 gives for it. " <>
      "The transport schema, screen-document.schema.json, stays the contract for carrying a document, with type an open string. " <>
      "What a schema cannot state - a condition that parses, a template in the subset, a key used once in the document - stays a finding the runtime raises. " <>
      "A version 2 document spells a screen's and a container's children elements, and a version 1 document, or one declaring no version, spells them nodes. " <>
      containers(spec)
  end

  defp containers(spec) do
    if "row" in all_types(spec),
      do:
        "The containers group and row, and the weight a row's child carries, are a version 2 document's only.",
      else: "The set holds neither group nor row, so no element carries a weight."
  end

  defp ref(name), do: %{"$ref" => "#/definitions/#{name}"}

  defp key, do: %{"type" => "string", "pattern" => Document.key_pattern()}

  defp screen(version) do
    children = Map.fetch!(@spellings, version)

    %{
      "description" =>
        "A screen of a version #{version} document: its key, its title, and its elements under #{children}.",
      "type" => "object",
      "required" => ["key", children],
      "additionalProperties" => false,
      "properties" => %{
        "key" => key(),
        "title" => %{"type" => "string"},
        children => %{"type" => "array", "items" => ref("element_version_#{version}")}
      }
    }
  end

  defp element(version, types, spec) do
    %{
      "description" =>
        "An element of a version #{version} document: one of the enumerated types, with the fields that type takes.",
      "type" => "object",
      "required" => ["type"],
      "properties" => %{"type" => %{"enum" => types}},
      "allOf" =>
        Enum.map(types, fn type ->
          %{
            "if" => %{"required" => ["type"], "properties" => %{"type" => %{"const" => type}}},
            "then" => branch(type, version, types, spec)
          }
        end)
    }
  end

  defp branch(type, version, types, %{kinds: kinds}) do
    case Map.fetch(kinds, type) do
      {:ok, {_module, fragment}} -> fragment
      :error -> typed(type, version, types)
    end
  end

  defp typed(type, version, types) do
    %{required: required, optional: optional} = fields(type)

    optional =
      if version == 2 and "row" in types, do: optional ++ @version_two_optional, else: optional

    alternatives = Map.get(@alternatives, type, %{})
    spell = fn field -> spelling(field, version) end
    always = required -- Map.keys(alternatives)

    base = %{
      "description" => sentence!(type),
      "required" => Enum.map(always, spell),
      "additionalProperties" => false,
      "properties" =>
        Map.new(required ++ optional, fn field ->
          {spell.(field), property(field, type, version)}
        end)
    }

    case Enum.to_list(alternatives) do
      [] ->
        base

      pairs ->
        Map.put(
          base,
          "allOf",
          for {field, other} <- pairs do
            %{
              "oneOf" => [
                %{"required" => [spell.(field)]},
                %{"required" => [spell.(other)]}
              ]
            }
          end
        )
    end
  end

  defp spelling(:elements, version), do: Map.fetch!(@spellings, version)
  defp spelling(field, _version), do: Atom.to_string(field)

  defp property(:type, type, _version), do: %{"const" => type}
  defp property(:key, _type, _version), do: key()
  defp property(:condition, _type, _version), do: %{"type" => "string"}
  defp property(:checks, _type, _version), do: %{"type" => "array", "items" => ref("check")}

  defp property(:elements, _type, version),
    do: %{"type" => "array", "items" => ref("element_version_#{version}")}

  defp property(:weight, _type, _version), do: %{"type" => "number", "exclusiveMinimum" => 0}

  defp property(field, "row", _version) when field in [:align, :justify],
    do: %{"enum" => Map.fetch!(Row.members(), field)}

  defp property(:answer_options, _type, _version) do
    %{
      "type" => "array",
      "items" => %{
        "type" => "object",
        "required" => ["value", "label"],
        "additionalProperties" => false,
        "properties" => %{
          "value" => key(),
          "label" => %{"type" => "string"},
          "description" => %{}
        }
      }
    }
  end

  defp property(_field, _type, _version), do: %{}

  defp check do
    %{
      "description" =>
        "A question's check: a condition its response has to satisfy, the author's code and the message shown when it does not.",
      "type" => "object",
      "required" => Enum.map(Checks.fields(), &Atom.to_string/1),
      "additionalProperties" => false,
      "properties" => %{
        "condition" => %{"type" => "string"},
        "code" => %{"type" => "string", "pattern" => Checks.code_pattern()},
        "message" => %{"type" => "string", "minLength" => 1}
      }
    }
  end

  # -- the instructions --------------------------------------------------------

  @doc false
  @spec instructions() :: String.t()
  def instructions, do: instructions(no_set())

  @spec instructions(spec()) :: String.t()
  defp instructions(spec) do
    sections =
      spec
      |> all_types()
      |> Enum.map(fn type ->
        case Map.fetch(spec.kinds, type) do
          {:ok, {module, fragment}} -> kind_section(type, module, fragment)
          :error -> section(type)
        end
      end)

    preamble(spec) <> Enum.join(sections, "\n")
  end

  defp section(type) do
    %{required: required, optional: optional} = fields(type)

    """
    ## #{type}

    #{sentence!(type)}

    Required: #{list(required -- @shared_required, type)}.
    Optional: #{list(optional -- [:checks | @shared_optional], type)}.
    """
  end

  defp kind_section(type, module, fragment) do
    %{required: required, optional: optional} = kind_fields(module)

    sentence =
      case fragment do
        %{"description" => description} when is_binary(description) -> description <> "\n\n"
        _fragment -> ""
      end

    """
    ## #{type}

    #{sentence}Required: #{list(required -- @shared_required, type)}.
    Optional: #{list(optional -- @shared_optional, type)}.
    """
  end

  defp preamble(%{set: nil}) do
    """
    # Screen elements

    Generated by `mix riddler.authoring` from the element type registry; never
    edited by hand. One short text per element type a screen document may
    carry, for an author or an authoring tool. The authoring schema beside
    this file, `screen-authoring.schema.json`, states the same fields as a
    JSON Schema.

    Every element carries `type`, one of the types below, and `key`, a lower
    case letter followed by lower case letters, digits and underscores, used
    once in the whole document. Every element may carry `condition`,
    `accessible_label` and `accessible_description`, and a question may carry
    `checks`. The fields below are each type's own. A version 2 document
    spells a variant's candidates `elements`; a version 1 document spells
    them `nodes`. `group` and `row` are types of a version 2 document only,
    and any element of a version 2 document may carry `weight`, a number
    above zero, which is admitted on a row's child alone.

    """
  end

  defp preamble(%{set: {:core, name}} = spec) do
    """
    # Screen elements: #{name}

    Generated by `mix riddler.authoring` from the element type registry; never
    edited by hand. One short text per element type of the set `#{name}`,
    for an author or an authoring tool writing a screen document for a client
    that supports that set. The authoring schema beside this file,
    `screen-authoring.schema.json`, states the same fields as a JSON Schema.

    #{common_fields()}

    #{container_note(spec)}

    """
  end

  defp preamble(%{set: {:host, name}} = spec) do
    """
    # Screen elements: #{name}

    Generated by `mix riddler.authoring` from the element type registry and
    the type set `#{name}`; never edited by hand. One short text per element
    type a screen document admitted with that set may carry: the types the
    registry knows and the set's own kinds. A kind's text is the
    `description` of the fragment its set gives for it, where there is one,
    and its fields are the ones its module names that admission reads. The
    authoring schema beside this file, `screen-authoring.schema.json`, states
    the registry's types as a JSON Schema and each kind by its fragment.

    #{common_fields()}

    #{container_note(spec)}

    """
  end

  defp common_fields do
    String.trim_trailing("""
    Every element carries `type`, one of the types below, and `key`, a lower
    case letter followed by lower case letters, digits and underscores, used
    once in the whole document. Every element may carry `condition`,
    `accessible_label` and `accessible_description`, and a question may carry
    `checks`. The fields below are each type's own. A version 2 document
    spells a variant's candidates `elements`; a version 1 document spells
    them `nodes`.
    """)
  end

  defp container_note(spec) do
    if "row" in all_types(spec) do
      String.trim_trailing("""
      `group` and `row` are types of a version 2 document only, and any element
      of a version 2 document may carry `weight`, a number above zero, which is
      admitted on a row's child alone.
      """)
    else
      String.trim_trailing("""
      The set holds neither `group` nor `row`, so no element carries `weight`.
      """)
    end
  end

  defp list(fields, type) do
    alternatives = Map.get(@alternatives, type, %{})
    others = Map.values(alternatives)

    fields
    |> Enum.reject(&(&1 in others))
    |> Enum.map(fn field ->
      case Map.fetch(alternatives, field) do
        {:ok, other} -> "`#{field}` or `#{other}`"
        :error -> "`#{field}`"
      end
    end)
    |> case do
      [] -> "none"
      names -> Enum.join(names, ", ")
    end
  end
end
