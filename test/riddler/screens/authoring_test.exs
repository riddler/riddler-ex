defmodule Riddler.Screens.AuthoringTest do
  @moduledoc """
  The authoring schema and the element instructions in `priv/authoring/`:
  that the committed files are the ones the registry gives, that the schema
  takes each type's fields from the registry, and that it agrees with what
  `Riddler.Screens.Document.validate/1` accepts over every corpus document.
  """

  use ExUnit.Case, async: true

  alias Riddler.Corpus
  alias Riddler.Corpus.TestKinds.Library
  alias Riddler.Screens.Authoring
  alias Riddler.Screens.Checks
  alias Riddler.Screens.Document
  alias Riddler.Screens.Registry

  # Sets a host might write, for the pair of a host's set: one whose kind's
  # fragment carries a description, and four the pair cannot be written
  # from.
  defmodule SeatMap do
    @moduledoc false
    @behaviour Riddler.Screens.Type
    @impl true
    def fields, do: %{required: [], optional: []}
    @impl true
    def validate(_element), do: []
  end

  defmodule Described do
    @moduledoc false
    def name, do: "library.rooms/1"
    def types, do: %{"seat_map" => SeatMap}
    def schema("seat_map"), do: %{"description" => "A map of the reading room."}
  end

  defmodule NoSchema do
    @moduledoc false
    def name, do: "library.rooms/1"
    def types, do: %{"seat_map" => SeatMap}
  end

  defmodule BadFragment do
    @moduledoc false
    def name, do: "library.rooms/1"
    def types, do: %{"seat_map" => SeatMap}
    def schema(_type), do: "a seat map"
  end

  defmodule Unanswered do
    @moduledoc false
    def name, do: "library.rooms/1"
    def types, do: %{"seat_map" => SeatMap}
    def schema("another_type"), do: %{}
  end

  defmodule Misnamed do
    @moduledoc false
    def name, do: "library rooms"
    def types, do: %{"seat_map" => SeatMap}
    def schema(_type), do: %{}
  end

  @schema_path "priv/authoring/screen-authoring.schema.json"
  @instructions_path "priv/authoring/screen-elements.md"
  @transport_path "priv/schemas/screen-document.schema.json"

  # Every corpus case input that carries a screen document.
  @document_files [
    "corpus/screens/admit.json",
    "corpus/screens/resolve.json",
    "corpus/screens/validate_screen.json",
    "corpus/screens/seal_secrets.json",
    "corpus/journey/present.json"
  ]

  # The findings the authoring schema states as a structural rule, so a
  # document refused with only these is refused by the schema too.
  @structural_codes [
    "document.unknown_kind",
    "document.invalid_schema_version",
    "document.other_version_spelling",
    "document.unknown_type",
    "document.missing_field",
    "document.invalid_key",
    "document.conflicting_options"
  ]

  describe "the committed files" do
    # Sabotage: changed one byte of priv/authoring/screen-elements.md; drift
    # reported it as differing and this test went red.
    test "are the bytes the registry gives, so a hand edit or a stale file is red" do
      assert Authoring.drift(File.cwd!()) == []
    end

    # Sabotage: made compare/2 answer nil for a file that differs; the
    # changed copy read as no drift and this test went red.
    test "a copy that differs or is missing is reported as drift" do
      root = Path.join(System.tmp_dir!(), "authoring-drift-#{System.unique_integer([:positive])}")
      on_exit(fn -> File.rm_rf!(root) end)

      assert Enum.sort(Authoring.drift(root)) ==
               [{@schema_path, :missing}, {@instructions_path, :missing}]

      Authoring.write(root)
      assert Authoring.drift(root) == []

      File.write!(Path.join(root, @instructions_path), "edited by hand\n")
      assert Authoring.drift(root) == [{@instructions_path, :differs}]
    end
  end

  describe "the schema takes each type from the registry" do
    # Sabotage: dropped :alt from the image type's required fields; the
    # schema's image branch no longer required it and this test went red.
    # And again, enumerating every registered type for version 1 too; the
    # version 1 enum carried group and row and this test went red.
    test "enumerates the registered types and, per type, exactly their fields" do
      schema = Corpus.read(@schema_path)

      for version <- ["1", "2"] do
        types = Registry.types(String.to_integer(version))
        element = schema["definitions"]["element_version_#{version}"]
        assert element["properties"]["type"]["enum"] == types

        branches =
          Map.new(element["allOf"], &{&1["if"]["properties"]["type"]["const"], &1["then"]})

        assert Enum.sort(Map.keys(branches)) == types

        for type <- types do
          {:ok, module} = Registry.fetch(type)
          %{required: required, optional: optional} = module.fields()
          spell = &spelling(&1, version)

          checks = if type in Checks.question_types(), do: ["checks"], else: []
          weight = if version == "2", do: ["weight"], else: []

          expected =
            Enum.uniq(
              ~w(type key condition accessible_label accessible_description) ++
                checks ++ weight ++ Enum.map(required ++ (optional -- refused(type)), spell)
            )

          assert Enum.sort(Map.keys(branches[type]["properties"])) == Enum.sort(expected)

          stated_required =
            branches[type]["required"] ++
              Enum.flat_map(Map.get(branches[type], "allOf", []), fn alt ->
                [%{"required" => [field]}, %{"required" => [_other]}] = alt["oneOf"]
                [field]
              end)

          assert Enum.sort(stated_required) ==
                   Enum.sort(["type", "key" | Enum.map(required, spell)])

          assert branches[type]["additionalProperties"] == false
        end
      end
    end

    # Sabotage: changed one byte of the text type's sentence in the committed
    # instructions; its section no longer read the sentence and this test
    # went red.
    test "every type carries an instruction sentence and a section in the instructions" do
      instructions = File.read!(@instructions_path)

      for type <- Registry.types() do
        assert Map.has_key?(Authoring.sentences(), type)
        assert instructions =~ "## #{type}\n\n#{Authoring.sentences()[type]}\n"
      end
    end

    # Sabotage: printed an alternative's two fields as two separate names in
    # list/2 and regenerated; the choice question's Required line changed and
    # this test went red.
    test "the instructions list each type's required and optional fields" do
      instructions = File.read!(@instructions_path)

      assert instructions =~
               "Required: `label`, `select`, `answer_options` or `answer_options_from`.\n"

      assert instructions =~
               "## image\n\n#{Authoring.sentences()["image"]}\n\nRequired: `src`, `alt`.\nOptional: `size`, `fit`.\n"

      assert instructions =~
               "## divider\n\n#{Authoring.sentences()["divider"]}\n\nRequired: none.\nOptional: none.\n"

      assert instructions =~
               "## secret_question\n\n#{Authoring.sentences()["secret_question"]}\n\nRequired: `label`.\nOptional: `required`, `help`, `messages`.\n"
    end
  end

  describe "hand-built documents against the schema" do
    setup do
      %{schema: @schema_path |> Corpus.read() |> ExJsonSchema.Schema.resolve()}
    end

    # Sabotage: made the choice question's alternative an anyOf and
    # regenerated; the question carrying both forms validated and this test
    # went red.
    test "a choice question carries answer_options or answer_options_from, exactly one",
         %{schema: schema} do
      question = %{
        "type" => "choice_question",
        "key" => "plan",
        "label" => "Plan",
        "select" => "one"
      }

      options = [%{"value" => "monthly", "label" => "Monthly"}]

      assert valid?(schema, [Map.put(question, "answer_options", options)])
      assert valid?(schema, [Map.put(question, "answer_options_from", "context.plans")])
      refute valid?(schema, [question])

      refute valid?(schema, [
               question
               |> Map.put("answer_options", options)
               |> Map.put("answer_options_from", "context.plans")
             ])
    end

    # Sabotage: emptied the refused fields of a secret question and
    # regenerated; a secret question carrying a default validated and this
    # test went red.
    test "a secret question carries no default and no prefill", %{schema: schema} do
      secret = %{"type" => "secret_question", "key" => "card_pin", "label" => "PIN"}

      assert valid?(schema, [secret])
      refute valid?(schema, [Map.put(secret, "default", "1234")])
      refute valid?(schema, [Map.put(secret, "prefill", "context.pin")])
    end

    # Sabotage: dropped the code pattern and the message minLength from the
    # check definition and regenerated; the malformed checks validated and
    # this test went red.
    test "a check carries a condition, an author's code and a message, and nothing else",
         %{schema: schema} do
      check = %{
        "condition" => "responses.age >= 18",
        "code" => "check.adult",
        "message" => "Adults only."
      }

      question = %{"type" => "text_question", "key" => "age", "label" => "Age"}
      with_check = &valid?(schema, [Map.put(question, "checks", [&1])])

      assert with_check.(check)
      refute with_check.(%{check | "code" => "adult"})
      refute with_check.(%{check | "message" => ""})
      refute with_check.(Map.put(check, "severity", "high"))
      refute with_check.(Map.delete(check, "condition"))

      refute valid?(schema, [
               %{"type" => "text", "key" => "note", "text" => "x", "checks" => [check]}
             ])
    end
  end

  describe "the pairs of the package's own sets" do
    # Sabotage: changed one byte of
    # priv/authoring/riddler.screens/1/screen-elements.md; drift reported it
    # as differing and this test went red.
    test "are committed as the registry gives them, beside the pair with no set" do
      assert Authoring.core_sets() == ["riddler.screens/1", "riddler.screens/2"]

      assert Enum.map(Authoring.package_files(), &elem(&1, 0)) ==
               [@schema_path, @instructions_path] ++
                 for(
                   set <- Authoring.core_sets(),
                   file <- ["screen-authoring.schema.json", "screen-elements.md"],
                   do: "priv/authoring/#{set}/#{file}"
                 )

      assert Authoring.drift(File.cwd!(), Authoring.package_files()) == []
    end

    # Sabotage: made core/1 keep every registry type for each version and
    # regenerated; riddler.screens/1 carried group and row and this test
    # went red.
    test "each schema enumerates the set's types alone, per version" do
      held = %{"1" => Registry.types(1), "2" => Registry.types(2)}

      for {set, number} <- [{"riddler.screens/1", "1"}, {"riddler.screens/2", "2"}],
          version <- ["1", "2"] do
        schema = Corpus.read("priv/authoring/#{set}/screen-authoring.schema.json")
        element = schema["definitions"]["element_version_#{version}"]
        types = Enum.filter(Registry.types(String.to_integer(version)), &(&1 in held[number]))

        assert element["properties"]["type"]["enum"] == types
        assert schema["title"] == "Screen document for authoring, #{set}"

        branches = Enum.map(element["allOf"], & &1["if"]["properties"]["type"]["const"])
        assert branches == types
      end
    end

    # Sabotage: dropped the "row" test from typed/3, so every version 2
    # element named weight, and regenerated; riddler.screens/1's version 2
    # heading carried weight and this test went red.
    test "a set without row names no weight, and riddler.screens/2 does" do
      weight? = fn set ->
        "priv/authoring/#{set}/screen-authoring.schema.json"
        |> Corpus.read()
        |> get_in(["definitions", "element_version_2", "allOf"])
        |> Enum.map(&Map.has_key?(&1["then"]["properties"], "weight"))
      end

      refute Enum.any?(weight?.("riddler.screens/1"))
      assert Enum.all?(weight?.("riddler.screens/2"))

      refute File.read!("priv/authoring/riddler.screens/1/screen-elements.md") =~ "## row"
      assert File.read!("priv/authoring/riddler.screens/2/screen-elements.md") =~ "## row\n"
    end

    # Sabotage: gave core/1 the kinds of the library's test set; the
    # riddler.screens/1 files named branch_picker and this test went red.
    test "no host's kind reaches a core set's files" do
      for {path, contents} <- Authoring.package_files() do
        refute contents =~ "branch_picker", "#{path} names a host's kind"
      end
    end

    # Sabotage: made core/1 keep every registry type and regenerated;
    # documents showing a group validated against riddler.screens/1 and this
    # test went red.
    test "riddler.screens/1 takes every accepted document showing only its types, and refuses group and row" do
      schema =
        "priv/authoring/riddler.screens/1/screen-authoring.schema.json"
        |> Corpus.read()
        |> ExJsonSchema.Schema.resolve()

      accepted = for {name, doc} <- documents(), match?({:ok, _}, verdict(doc)), do: {name, doc}
      {inside, outside} = Enum.split_with(accepted, fn {_name, doc} -> core_one?(doc) end)

      refute inside == []
      refute outside == []

      assert for(
               {name, doc} <- inside,
               not ExJsonSchema.Validator.valid?(schema, drop_weight(read_fields(doc))),
               do: name
             ) == []

      assert for(
               {name, doc} <- outside,
               ExJsonSchema.Validator.valid?(schema, read_fields(doc)),
               do: name
             ) == []
    end
  end

  describe "the pair of a host's set" do
    setup do
      [schema, instructions] = Authoring.set_files([Library])

      %{
        files: [schema, instructions],
        schema: schema |> elem(1) |> JSON.decode!(),
        instructions: elem(instructions, 1)
      }
    end

    # Sabotage: wrote a host set's pair under the bare --into directory
    # instead of one named for the set; the paths lost library.kinds/1 and
    # this test went red.
    test "is named for the set", %{files: files} do
      assert Enum.map(files, &elem(&1, 0)) == [
               "library.kinds/1/screen-authoring.schema.json",
               "library.kinds/1/screen-elements.md"
             ]
    end

    # Sabotage: dropped the kinds from host/1's types; branch_picker left the
    # enum and this test went red.
    test "enumerates the registry's types and the set's kinds, each kind its fragment",
         %{schema: schema} do
      for version <- [1, 2] do
        element = schema["definitions"]["element_version_#{version}"]
        types = Enum.sort(["branch_picker" | Registry.types(version)])
        assert element["properties"]["type"]["enum"] == types

        branches =
          Map.new(element["allOf"], &{&1["if"]["properties"]["type"]["const"], &1["then"]})

        assert branches["branch_picker"] == Library.schema("branch_picker")
        assert Map.has_key?(branches["heading"]["properties"], "weight") == (version == 2)
      end

      assert schema["title"] == "Screen document for authoring, library.kinds/1"
    end

    # Sabotage: read the kind's fields without leaving out required and
    # format; the kind's Optional line named them and this test went red.
    test "lists a kind's fields as admission reads them", %{instructions: instructions} do
      assert instructions =~ "# Screen elements: library.kinds/1\n"
      assert instructions =~ "## branch_picker\n\nRequired: `label`.\nOptional: `region`.\n"
      assert instructions =~ "## row\n"
    end

    # Sabotage: ignored the fragment's description in kind_section/3; the
    # kind's section lost its sentence and this test went red.
    test "takes a kind's sentence from its fragment's description" do
      [_schema, {_path, instructions}] = Authoring.set_files([Described])
      assert instructions =~ "## seat_map\n\nA map of the reading room.\n\nRequired: none.\n"
    end

    # Sabotage: made branch/4 answer a schema refusing every element for a
    # kind; the document showing the kind was refused and this test went
    # red.
    test "validates a document showing the kind, as admission with the set accepts it",
         %{schema: schema} do
      schema = ExJsonSchema.Schema.resolve(schema)

      doc = %{
        "schema_version" => 2,
        "screens" => [
          %{
            "key" => "branch",
            "elements" => [
              %{"type" => "branch_picker", "key" => "home_branch", "label" => "Your branch"},
              %{"type" => "button", "key" => "next", "label" => "Next", "outcome" => "picked"}
            ]
          }
        ]
      }

      assert {:ok, _} =
               doc |> Document.admit(sets: [Library]) |> Document.validate(sets: [Library])

      assert ExJsonSchema.Validator.valid?(schema, doc)

      unknown =
        put_in(doc, ["screens", Access.at(0), "elements", Access.at(0), "type"], "seat_map")

      refute ExJsonSchema.Validator.valid?(schema, unknown)
    end

    # Sabotage: removed the schema/1 check from host/1; the set without it
    # raised UndefinedFunctionError instead and this test went red. And
    # again, removing the rescue from fragment!/2; the set whose schema/1
    # has no clause for its type raised FunctionClauseError and this test
    # went red.
    test "a set the pair cannot be written from raises naming it" do
      assert_raise ArgumentError,
                   ~r/NoSchema is not a type set: it does not export schema\/1/,
                   fn ->
                     Authoring.set_files([NoSchema])
                   end

      assert_raise ArgumentError,
                   ~r/BadFragment answers schema\("seat_map"\) with .*not a JSON Schema fragment/,
                   fn ->
                     Authoring.set_files([BadFragment])
                   end

      assert_raise ArgumentError, ~r/Misnamed is named "library rooms".*not of the shape/, fn ->
        Authoring.set_files([Misnamed])
      end

      assert_raise ArgumentError, ~r/Unanswered answers no schema\("seat_map"\)/, fn ->
        Authoring.set_files([Unanswered])
      end
    end
  end

  describe "the answers with no set named" do
    # Sabotage: made files/0 answer the pair of riddler.screens/2; files/0
    # no longer equalled the pair built from schema/0 and instructions/0 and
    # this test went red.
    test "are the pair at the top of priv/authoring, as before" do
      assert Authoring.paths() == [@schema_path, @instructions_path]
      assert Enum.map(Authoring.files(), &elem(&1, 0)) == Authoring.paths()
      assert Authoring.files() == Enum.take(Authoring.package_files(), 2)

      assert Authoring.files() == [
               {@schema_path, Corpus.canonical(Authoring.schema())},
               {@instructions_path, Authoring.instructions()}
             ]

      assert Authoring.schema()["title"] == "Screen document for authoring"
    end
  end

  describe "the transport schema" do
    # Sabotage: added an enum to the transport schema's element type; this
    # test went red.
    test "keeps type an open string" do
      element = Corpus.read(@transport_path)["definitions"]["element"]
      assert element["properties"]["type"]["type"] == "string"
      refute Map.has_key?(element["properties"]["type"], "enum")
    end
  end

  describe "agreement with validate/1 over the corpus documents" do
    setup do
      %{schema: @schema_path |> Corpus.read() |> ExJsonSchema.Schema.resolve()}
    end

    # Sabotage: removed "accessible_label" from the fields every element
    # shares; the corpus documents carrying it failed the schema and this
    # test went red.
    test "every document validate/1 accepts validates, once the fields it drops are dropped",
         %{schema: schema} do
      accepted = for {name, doc} <- documents(), match?({:ok, _}, verdict(doc)), do: {name, doc}
      refute accepted == []

      failing =
        for {name, doc} <- accepted,
            {:error, errors} <- [ExJsonSchema.Validator.validate(schema, read_fields(doc))],
            do: {name, errors}

      assert failing == []
    end

    # Sabotage: removed "additionalProperties" => false from each type's
    # branch; the documents carrying a field their type does not name
    # validated and this test went red.
    test "an accepted document carrying a field admit/1 drops is refused, and only such a one",
         %{schema: schema} do
      {dropping, exact} =
        documents()
        |> Enum.filter(fn {_name, doc} -> match?({:ok, _}, verdict(doc)) end)
        |> Enum.split_with(fn {_name, doc} -> read_fields(doc) != doc end)

      refute dropping == []

      assert for({name, doc} <- dropping, ExJsonSchema.Validator.valid?(schema, doc), do: name) ==
               []

      assert for({name, doc} <- exact, not ExJsonSchema.Validator.valid?(schema, doc), do: name) ==
               []
    end

    # Sabotage: removed "additionalProperties" => false from each type's
    # branch; a corpus value admit/1 refuses validated and this test went
    # red.
    test "every value admit/1 says is not a document is refused by the schema", %{schema: schema} do
      not_documents =
        for {name, doc} <- documents(), verdict(doc) == :not_a_document, do: {name, doc}

      refute not_documents == []

      passing =
        for {name, doc} <- not_documents, ExJsonSchema.Validator.valid?(schema, doc), do: name

      assert passing == []
    end

    # Sabotage: dropped the "required" of each type's branch; the
    # missing-field documents validated and this test went red.
    test "every document refused only for a structural rule is refused by the schema",
         %{schema: schema} do
      structural =
        for {name, doc} <- documents(),
            {:error, findings} <- [verdict(doc)],
            Enum.all?(findings, &(&1.code in @structural_codes)),
            do: {name, doc}

      refute structural == []

      passing =
        for {name, doc} <- structural, ExJsonSchema.Validator.valid?(schema, doc), do: name

      assert passing == []
    end
  end

  # Whether every element of a document, at any depth, is of a type of
  # riddler.screens/1.
  defp core_one?(doc) do
    doc["screens"] |> Enum.flat_map(&element_types/1) |> Enum.all?(&(&1 in Registry.types(1)))
  end

  defp element_types(%{} = map) do
    own = if is_binary(map["type"]), do: [map["type"]], else: []
    children = for key <- ["elements", "nodes"], is_list(map[key]), child <- map[key], do: child
    own ++ Enum.flat_map(children, &element_types/1)
  end

  defp element_types(_other), do: []

  # A document showing no row has no row's child, so admission drops every
  # weight it carries.
  defp drop_weight(%{} = map),
    do: map |> Map.delete("weight") |> Map.new(fn {k, v} -> {k, drop_weight(v)} end)

  defp drop_weight(list) when is_list(list), do: Enum.map(list, &drop_weight/1)
  defp drop_weight(other), do: other

  # A decoded document with every field admit/1 carries nowhere removed: on
  # the envelope, a screen, an element, an option and a check, the fields it
  # reads and no other, written independently of the module under test.
  defp read_fields(doc) do
    own = if doc["schema_version"] == 2, do: "elements", else: "nodes"

    doc
    |> Map.take(~w(id kind metadata schema_version screens))
    |> Map.update!("screens", fn screens -> Enum.map(screens, &read_screen(&1, own)) end)
  end

  defp read_screen(screen, own) do
    screen
    |> Map.take(["key", "title", own])
    |> Map.update!(own, fn elements -> Enum.map(elements, &read_element(&1, own)) end)
  end

  defp read_element(element, own) do
    version = if own == "elements", do: 2, else: 1
    {:ok, module} = Registry.fetch(element["type"], version)
    %{required: required, optional: optional} = module.fields()
    weight = if version == 2, do: ["weight"], else: []

    names =
      ~w(type key condition checks accessible_label accessible_description) ++
        weight ++
        Enum.map(required ++ optional, &if(&1 == :elements, do: own, else: Atom.to_string(&1)))

    element
    |> Map.take(names)
    |> update_present(own, fn children -> Enum.map(children, &read_element(&1, own)) end)
    |> update_present("answer_options", fn options ->
      Enum.map(options, &Map.take(&1, ~w(value label description)))
    end)
    |> update_present("checks", fn checks ->
      Enum.map(checks, &Map.take(&1, ~w(condition code message)))
    end)
  end

  defp update_present(map, key, fun) do
    if Map.has_key?(map, key), do: Map.update!(map, key, fun), else: map
  end

  defp valid?(schema, elements) do
    doc = %{"schema_version" => 2, "screens" => [%{"key" => "signup", "elements" => elements}]}
    ExJsonSchema.Validator.valid?(schema, doc)
  end

  defp verdict(doc) do
    case Document.admit(doc) do
      nil -> :not_a_document
      admitted -> Document.validate(admitted)
    end
  end

  defp documents do
    for path <- @document_files,
        test_case <- Corpus.cases(path),
        Map.has_key?(test_case["input"], "document"),
        do: {"#{path}: #{test_case["name"]}", test_case["input"]["document"]}
  end

  defp spelling(:elements, "1"), do: "nodes"
  defp spelling(field, _version), do: Atom.to_string(field)

  defp refused("secret_question"), do: [:default, :prefill]
  defp refused(_type), do: []
end
