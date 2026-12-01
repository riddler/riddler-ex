defmodule Riddler.Screens.DocumentTest do
  use ExUnit.Case, async: true

  doctest Riddler.Screens.Document
  doctest Riddler.Screens.Registry
  doctest Riddler.Screens.Type.Button
  doctest Riddler.Screens.Type.Heading
  doctest Riddler.Screens.Type.Text
  doctest Riddler.Screens.Type.TextQuestion
  doctest Riddler.Screens.Type.Variant

  alias Riddler.Screens.Document

  # test/fixtures/signup_screens.json is a verbatim copy of
  # priv/fixtures/signup_screens.json in the statifier_examples repository,
  # read at 9d288c9. It is the signup wizard a host already authors by hand,
  # and it is the worked case the screen document has to admit.
  @fixture "test/fixtures/signup_screens.json"

  defp fixture_json, do: @fixture |> File.read!() |> Jason.decode!()

  defp screen(nodes, overrides \\ %{}) do
    Map.merge(
      %{"key" => "account", "title" => "Create your account", "nodes" => nodes},
      overrides
    )
  end

  defp document(nodes, overrides \\ %{}) do
    %{
      "schema_version" => 1,
      "id" => "edoc_signup_screens",
      "screens" => [screen(nodes, overrides)]
    }
  end

  defp findings(raw) do
    {:error, findings} = raw |> Document.admit() |> Document.validate()
    findings
  end

  defp codes(raw), do: raw |> findings() |> Enum.map(& &1.code)

  # The struct `admit/1` would build from `raw` if it took a value of the
  # wrong JSON type where the schema types one: every field is the atom of its
  # spelling, and a container's candidates are converted the same way.
  # `admit/1` answers `nil` for such a value, so a struct carrying one is
  # built by hand, as a host that never calls `admit/1` could build it - which
  # is what holds `validate/1` to answering such a struct rather than raising.
  defp hand_built(raw) do
    %Document{
      schema_version: raw["schema_version"],
      id: raw["id"],
      screens:
        Enum.map(raw["screens"], fn screen ->
          %{
            key: screen["key"],
            title: screen["title"],
            elements: Enum.map(screen["nodes"], &hand_built_node/1)
          }
        end)
    }
  end

  defp hand_built_node(node) do
    node
    |> Map.new(fn
      {"nodes", candidates} -> {:elements, Enum.map(candidates, &hand_built_node/1)}
      {spelling, value} -> {String.to_existing_atom(spelling), value}
    end)
    |> Map.put_new(:type, nil)
  end

  defp hand_built_findings(raw) do
    {:error, findings} = raw |> hand_built() |> Document.validate()
    findings
  end

  # One document per way of writing a value of the wrong JSON type into a
  # field the document schema types, each named for where it goes wrong: the
  # eight typed scalars, `null` among the values, and a `nodes` on an element
  # whose type reads none. Every one is refused by the schema, and so every
  # one is not a document to `admit/1` either.
  defp wrong_typed do
    node = %{"type" => "text", "key" => "account_intro", "text" => "Hi"}
    heading = %{"type" => "heading", "key" => "account_heading", "level" => 1, "text" => "Hi"}
    strings = [7, 1.5, true, nil, ["account"], %{"name" => "account"}]
    not_integers = ["1", 1.5, true, nil, [1], %{"version" => 1}]

    envelope =
      for {field, values} <- [
            {"id", strings},
            {"kind", strings},
            {"schema_version", not_integers}
          ],
          value <- values do
        {"the envelope's #{field} as #{inspect(value)}", Map.put(document([node]), field, value)}
      end

    screen =
      for field <- ["key", "title"], value <- strings do
        {"a screen's #{field} as #{inspect(value)}", document([node], %{field => value})}
      end

    nodes =
      for field <- ["key", "type", "condition"], value <- strings do
        {"a node's #{field} as #{inspect(value)}", document([Map.put(node, field, value)])}
      end

    candidates =
      for {what, value} <- [
            {"a string", "two"},
            {"null", nil},
            {"a list of numbers", [1]},
            {"a list holding a node keyed 7", [Map.put(node, "key", 7)]},
            {"a list holding a node whose nodes are a string", [Map.put(node, "nodes", "two")]}
          ],
          {host, carrier} <- [
            {"a heading", heading},
            {"a text", node},
            {"a type the registry does not know", %{"type" => "carousel", "key" => "pictures"}}
          ] do
        {"#{host}'s nodes as #{what}", document([Map.put(carrier, "nodes", value)])}
      end

    envelope ++ screen ++ nodes ++ candidates
  end

  # The counting rule, applied to the raw JSON and to the admitted struct so
  # that the two can be compared. A leaf field is: each of the two envelope
  # fields the document carries, each entry of `metadata`, each screen's
  # `key` and `title`, and each field of each element - with a `writes` map
  # contributing one leaf per entry rather than one for the map. The
  # envelope's `kind` is decided rather than carried - it defaults to
  # "screens" when the document omits it - so it is a leaf on neither side.
  defp raw_leaves(raw) do
    envelope = Enum.count(["schema_version", "id"], &Map.has_key?(raw, &1))
    metadata = map_size(Map.get(raw, "metadata", %{}))

    screens =
      Enum.sum_by(raw["screens"], fn screen ->
        2 + Enum.sum_by(screen["nodes"], &raw_node_leaves/1)
      end)

    envelope + metadata + screens
  end

  defp raw_node_leaves(node) do
    Enum.sum_by(Map.to_list(node), fn
      {"writes", writes} -> map_size(writes)
      {"nodes", candidates} -> Enum.sum_by(candidates, &raw_node_leaves/1)
      {_field, _value} -> 1
    end)
  end

  defp struct_leaves(%Document{} = document) do
    envelope = Enum.count([document.schema_version, document.id], &(&1 != nil))
    metadata = map_size(document.metadata)

    screens =
      Enum.sum_by(document.screens, fn screen ->
        2 + Enum.sum_by(screen.elements, &struct_node_leaves/1)
      end)

    envelope + metadata + screens
  end

  defp struct_node_leaves(node) do
    Enum.sum_by(Map.to_list(node), fn
      {:writes, writes} -> map_size(writes)
      {:elements, candidates} -> Enum.sum_by(candidates, &struct_node_leaves/1)
      {_field, _value} -> 1
    end)
  end

  describe "the signup wizard fixture" do
    # Sabotage: make `validate/1` return `{:error, findings}` unconditionally
    # (drop the `[] -> {:ok, document}` clause) and this goes red.
    test "admits and validates with zero findings" do
      document = Document.admit(fixture_json())

      assert %Document{schema_version: 1, id: "edoc_signup_screens"} = document
      assert {:ok, ^document} = Document.validate(document)
    end

    # Sabotage: drop `:condition` from the document's common fields and the
    # admitted struct loses six leaves, so the two counts stop agreeing.
    test "round-trips 91 leaf fields: envelope, metadata entries, each screen key and title, each element field, one leaf per writes entry" do
      raw = fixture_json()
      document = Document.admit(raw)

      assert raw_leaves(raw) == 91
      assert struct_leaves(document) == 91
    end

    # Sabotage: return the accumulator unreversed from `admit_each/2` and the
    # screens and elements come back in reverse order.
    test "keeps every screen and element, in order, with its key" do
      raw = fixture_json()
      document = Document.admit(raw)

      assert Enum.map(document.screens, & &1.key) == ["account", "plan", "confirm"]

      assert Enum.map(document.screens, fn screen -> Enum.map(screen.elements, & &1.key) end) ==
               Enum.map(raw["screens"], fn screen ->
                 Enum.map(screen["nodes"], & &1["key"])
               end)
    end
  end

  describe "admit/1" do
    # Sabotage: remove the `admit(_raw), do: nil` catch-all and admitting a
    # binary raises instead of answering nil.
    test "answers nil for anything that is not a screen document" do
      assert Document.admit(nil) == nil
      assert Document.admit("not a document") == nil
      assert Document.admit([%{"key" => "account"}]) == nil
      assert Document.admit(%{}) == nil
      assert Document.admit(%{"screens" => "three of them"}) == nil
      assert Document.admit(%{"screens" => ["account"]}) == nil
      assert Document.admit(%{"screens" => [%{"key" => "account"}]}) == nil
      assert Document.admit(%{"screens" => [%{"nodes" => ["a heading"]}]}) == nil
      assert Document.admit(%{"screens" => [], "metadata" => "signup"}) == nil

      assert Document.admit(document([%{"type" => "variant", "key" => "v", "nodes" => "two"}])) ==
               nil
    end

    # Sabotage: made admit_metadata/1 answer {:ok, %{}} for a null again; the
    # null case came back admitted and this test went red. Made an absent
    # metadata refused too; the left-out assertion went red.
    test "refuses a metadata written as null, and admits one that is left out" do
      assert Document.admit(%{"screens" => [], "metadata" => nil}) == nil
      assert Document.admit(%{"screens" => [], "metadata" => %Document{}}) == nil
      assert %Document{metadata: %{}} = Document.admit(%{"screens" => []})
      assert %Document{metadata: %{}} = Document.admit(%{"screens" => [], "metadata" => %{}})
    end

    # Sabotage: admit the type-declared fields under their string keys and the
    # struct's atom-keyed reads go nil.
    test "builds an atom-keyed struct from the string-keyed decoded map, keeping metadata open" do
      document =
        Document.admit(%{
          "schema_version" => 1,
          "id" => "edoc_signup_screens",
          "metadata" => %{"name" => "Signup screens", "tenant" => "acme"},
          "screens" => [
            screen([
              %{"type" => "heading", "key" => "account_heading", "level" => 1, "text" => "Hi"}
            ])
          ]
        })

      assert document.metadata == %{"name" => "Signup screens", "tenant" => "acme"}

      assert [%{key: "account", title: "Create your account", elements: [node]}] =
               document.screens

      assert node == %{type: "heading", key: "account_heading", level: 1, text: "Hi"}
    end

    # Sabotage: add `:colour` to the text type's optional fields and the
    # unknown field is carried onto the admitted element.
    test "does not carry a field this version does not know" do
      document =
        Document.admit(
          document([
            %{"type" => "text", "key" => "account_intro", "text" => "Hello", "colour" => "red"}
          ])
        )

      assert [%{elements: [node]}] = document.screens
      assert node == %{type: "text", key: "account_intro", text: "Hello"}
    end

    # The record reserves `answer_options` for the select question types and
    # does not build them in this version, so a question carrying it today is
    # a known type carrying a field this version does not know: admitted, the
    # field dropped, and nothing said about it.
    #
    # Sabotage: add `:answer_options` to the text question type's optional
    # fields and the reserved field is carried onto the admitted element.
    test "does not carry answer_options, the field reserved for question types this version does not build" do
      raw =
        document([
          %{
            "type" => "text_question",
            "key" => "account_plan",
            "label" => "Which plan?",
            "answer_options" => ["monthly", "yearly"]
          }
        ])

      document = Document.admit(raw)

      assert [%{elements: [node]}] = document.screens
      assert node == %{type: "text_question", key: "account_plan", label: "Which plan?"}
      refute Map.has_key?(node, :answer_options)
      assert {:ok, ^document} = Document.validate(document)
    end

    # Sabotage: stop recursing into a variant's candidates and the inner element
    # keeps its string keys.
    test "admits a variant's candidates as elements" do
      document =
        Document.admit(
          document([
            %{
              "type" => "variant",
              "key" => "account_notice",
              "nodes" => [
                %{"type" => "text", "key" => "account_notice_default", "text" => "Welcome"}
              ]
            }
          ])
        )

      assert [%{elements: [variant]}] = document.screens
      assert variant.elements == [%{type: "text", key: "account_notice_default", text: "Welcome"}]
    end
  end

  describe "a value of the wrong JSON type where the schema types one" do
    # Sabotage: dropped `true <- typed?(raw, @envelope_scalars)` from
    # `admit/1`; an id of 7 was admitted and this went red. Again with the
    # screen's check dropped from `admit_screen/1`, and again with the element's
    # dropped from `admit_node/1`: red each time.
    test "is not a document, in every typed scalar and with every wrong type" do
      admitted = for {name, raw} <- wrong_typed(), Document.admit(raw) != nil, do: name

      assert admitted == []
    end

    # The agreement the schema's own description claims, checked from both
    # sides over every document above and the clean ones beside them: a value
    # the schema calls a document is admitted, and a value it does not is
    # not.
    #
    # Sabotage: made `unread_nodes/1` answer `:ok` whatever it was handed; a
    # heading carrying a string of elements was admitted while the schema refused
    # it, and this went red.
    test "agrees with the document schema in both directions" do
      schema =
        "priv/schemas/screen-document.schema.json"
        |> File.read!()
        |> Jason.decode!()
        |> ExJsonSchema.Schema.resolve()

      heading = %{"type" => "heading", "key" => "account_heading", "level" => 1, "text" => "Hi"}
      text = %{"type" => "text", "key" => "account_intro", "text" => "Hi"}
      conditional = Map.put(text, "condition", "context.returning == 'yes'")

      clean = [
        {"a document with every typed scalar written as its type",
         Map.put(document([conditional]), "kind", "screens")},
        {"a schema_version with no fractional part",
         Map.put(document([text]), "schema_version", 1.0)},
        {"a heading carrying a list of nodes", document([Map.put(heading, "nodes", [text])])},
        {"a heading carrying an empty list of nodes", document([Map.put(heading, "nodes", [])])}
      ]

      disagreements =
        for {name, raw} <- clean ++ wrong_typed(),
            schema_valid <- [ExJsonSchema.Validator.valid?(schema, raw)],
            admitted <- [Document.admit(raw) != nil],
            schema_valid != admitted,
            do: {name, schema_valid, admitted}

      assert disagreements == []
      assert Enum.all?(clean, fn {_name, raw} -> ExJsonSchema.Validator.valid?(schema, raw) end)
    end

    # The schema's draft counts a number with no fractional part as an
    # integer, and so does admission. Whether that number is the version this
    # package implements is not admission's question; that it is read as its
    # integer is checked under "a schema_version written with no fractional
    # part" below.
    #
    # Sabotage: dropped the float clause of `of_type?/2`; a schema_version of
    # 1.0 was refused and this went red.
    test "leaves a schema_version with no fractional part a document" do
      assert %Document{schema_version: version} =
               Document.admit(Map.put(document([]), "schema_version", 1.0))

      assert version == 1.0
    end

    # A `nodes` list on an element whose type reads none is the schema's to admit,
    # and it is admitted and dropped like any other field the type does not
    # name: nothing reads it, and the element validates as it would without it.
    #
    # Sabotage: made `admit_typed/3` put a `:elements` onto an element whose type
    # reads none when the document wrote one; the heading came back carrying
    # it and this went red.
    test "admits a list of elements on an element whose type reads none, and drops it" do
      heading = %{"type" => "heading", "key" => "account_heading", "level" => 1, "text" => "Hi"}
      text = %{"type" => "text", "key" => "account_intro", "text" => "Hi"}

      document = Document.admit(document([Map.put(heading, "nodes", [text])]))

      assert [%{elements: [node]}] = document.screens
      assert node == %{type: "heading", key: "account_heading", level: 1, text: "Hi"}
      assert {:ok, ^document} = Document.validate(document)
    end
  end

  describe "the envelope's kind" do
    # Sabotage: made `admit_kind/1` answer nil for an absent kind; the
    # defaulted document came back with no kind at all and this went red,
    # with every other document that names no kind red beside it.
    test "defaults to screens when the document names none, and the document is admitted" do
      raw = document([%{"type" => "text", "key" => "account_intro", "text" => "Hello"}])
      document = Document.admit(raw)

      refute Map.has_key?(raw, "kind")
      assert document.kind == "screens"
      assert {:ok, ^document} = Document.validate(document)
    end

    # Sabotage: dropped the `kind in @kinds` clause of `kind_findings/1`; the
    # screens kind raised a finding about itself and this went red, with every
    # other clean-validation test red beside it.
    test "is admitted with no finding when the document names the screens kind" do
      document =
        Document.admit(
          Map.put(
            document([%{"type" => "text", "key" => "account_intro", "text" => "Hello"}]),
            "kind",
            "screens"
          )
        )

      assert document.kind == "screens"
      assert {:ok, ^document} = Document.validate(document)
    end

    # Sabotage: made `kind_findings/1` return `[]` for every kind and a
    # document declaring a kind with no runtime validated clean, so this went
    # red.
    test "a kind this package has no runtime for is a finding naming the value and no element" do
      raw =
        Map.put(
          document([%{"type" => "text", "key" => "account_intro", "text" => "Hello"}]),
          "kind",
          "emails"
        )

      document = Document.admit(raw)

      assert document.kind == "emails"
      assert [finding] = findings(raw)
      assert finding.code == "document.unknown_kind"
      assert finding.field == "kind"
      assert finding.element_key == nil
      assert finding.message =~ "emails"
    end

    # Sabotage: dropped `kind: document.kind` from the resolved envelope and
    # the resolved document came back with a nil kind, so this went red.
    test "is carried through to the resolved document" do
      document =
        Document.admit(
          Map.put(
            document([%{"type" => "text", "key" => "account_intro", "text" => "Hello"}]),
            "kind",
            "screens"
          )
        )

      assert {:ok, resolved} = Riddler.Screens.resolve(document, %{})
      assert resolved.kind == "screens"
    end
  end

  describe "validate/1 refuses" do
    # Sabotage: make `Registry.fetch/1` answer `{:ok, Type.Text}` for an
    # unknown name and the unknown type is silently admitted.
    test "a type the registry does not know" do
      [finding] = findings(document([%{"type" => "carousel", "key" => "pictures"}]))

      assert finding.code == "document.unknown_type"
      assert finding.field == "type"
      assert finding.element_key == "pictures"
      assert finding.message =~ "carousel"
    end

    # Sabotage: report only keys used more than twice and the key used twice,
    # once on each screen, goes unreported.
    test "a key used twice anywhere in the document" do
      raw = %{
        "screens" => [
          screen([%{"type" => "text", "key" => "intro", "text" => "One"}]),
          screen([%{"type" => "text", "key" => "intro", "text" => "Two"}], %{"key" => "plan"})
        ]
      }

      [finding] = findings(raw)

      assert finding.code == "document.duplicate_key"
      assert finding.element_key == "intro"
      assert finding.message =~ "2 times"
    end

    # Sabotage: widen the key shape to `[a-zA-Z0-9_]+` and the camel-cased key
    # is admitted.
    test "a key that is missing or not lower snake case" do
      assert ["document.invalid_key"] =
               codes(document([%{"type" => "text", "key" => "AccountIntro", "text" => "Hi"}]))

      assert ["document.invalid_key"] =
               codes(document([%{"type" => "text", "key" => "_intro", "text" => "Hi"}]))

      assert ["document.invalid_key"] =
               codes(document([%{"type" => "text", "key" => "intro-1", "text" => "Hi"}]))

      [missing] = findings(document([%{"type" => "text", "text" => "Hi"}]))
      assert missing.code == "document.invalid_key"
      assert missing.element_key == nil
    end

    # Sabotage: anchored the key shape at `$` again, which also matches before
    # a final newline; both keys were admitted and this went red.
    test "a key ending in a newline is not key-shaped, on an element or a screen" do
      element = document([%{"type" => "text", "key" => "account_intro\n", "text" => "Hi"}])

      assert {:error,
              [%{code: "document.invalid_key", field: "key", element_key: "account_intro\n"}]} =
               element |> Document.admit() |> Document.validate()

      screen =
        document([%{"type" => "text", "key" => "intro", "text" => "Hi"}], %{"key" => "account\n"})

      assert {:error, [%{code: "document.invalid_key", element_key: "account\n"}]} =
               screen |> Document.admit() |> Document.validate()
    end

    # `admit/1` answers `nil` for a key that is not a string, so this is a
    # struct built by hand, and what it holds is that `validate/1` answers one.
    #
    # Sabotage: delete the non-string clause of `key_findings/2` and the
    # integer key falls through to the absent-key clause, which tells the
    # author the element carries no key when it carries one of the wrong form.
    test "a key that is there and is not a string, on a struct built by hand" do
      [finding] =
        hand_built_findings(document([%{"type" => "text", "key" => 7, "text" => "Hi"}]))

      assert finding.code == "document.invalid_key"
      assert finding.field == "key"
      assert finding.element_key == nil
      assert finding.message =~ "7"
      assert finding.message =~ "string"
      refute finding.message =~ "carries no key"
    end

    # Sabotage: drop the `is_binary/1` filter from `every_key/1` and the two
    # elements keyed 7 are reported as a duplicate key as well as an invalid one,
    # which says the document uses one key twice when it has no usable key.
    test "a non-string key used twice on a struct built by hand is not a duplicate" do
      raw = %{
        "screens" => [
          screen([
            %{"type" => "text", "key" => 7, "text" => "One"},
            %{"type" => "text", "key" => 7, "text" => "Two"}
          ])
        ]
      }

      assert Enum.map(hand_built_findings(raw), & &1.code) == [
               "document.invalid_key",
               "document.invalid_key"
             ]
    end

    # Sabotage: write `element_key: node[:key]` back into any one raise site that
    # coerces, and that finding carries the integer key, which the Finding
    # typespec does not admit and a host reading the key cannot use.
    #
    # Two of the sites below are not reachable that way. The invalid-key
    # finding that carries a usable key sits behind an `is_binary` guard, and
    # the duplicate-key finding behind an `is_binary` filter, so each has a
    # string before it names one and no raw-key re-wiring makes either emit
    # anything else. What covers those two is the exact code frequency alone:
    # drop their fixture elements and the frequency disagrees.
    #
    # `admit/1` answers `nil` for every key below that is not a string, so the
    # struct is built by hand.
    test "no finding carries a non-string element key" do
      raw = %{
        "screens" => [
          %{
            "key" => 1,
            "title" => "Keys",
            "nodes" => [
              %{"type" => "carousel", "key" => 7},
              %{
                "type" => "heading",
                "key" => 8,
                "level" => 9,
                "text" => "Hi",
                "condition" => "&&"
              },
              %{
                "type" => "button",
                "key" => 9,
                "label" => "{% include \"x\" %}",
                "outcome" => "went_back",
                "style" => 3,
                "validates" => 4,
                "writes" => "not a map"
              },
              %{"type" => "text_question", "key" => 10, "label" => "Name", "required" => 5},
              %{"type" => "variant", "key" => 11, "nodes" => []},
              %{"type" => "button", "key" => 12, "label" => "Go"},
              %{"type" => "text", "key" => 13, "text" => 5},
              %{"type" => "text_question", "key" => 14, "label" => "Name", "format" => "nope"},
              %{
                "type" => "text_question",
                "key" => 15,
                "label" => "Name",
                "format" => "pattern",
                "pattern" => 5
              },
              %{
                "type" => "variant",
                "key" => 16,
                "nodes" => [
                  %{"type" => "text", "key" => 17, "text" => "One"},
                  %{"type" => "text", "key" => 18, "text" => "Two"}
                ]
              },
              %{"type" => "button", "key" => 19, "label" => "Go", "outcome" => 6},
              %{"type" => "text", "key" => "BadKey", "text" => "Hi"},
              %{"type" => "text", "key" => "BadKey", "text" => "Hi"}
            ]
          }
        ]
      }

      raised = hand_built_findings(raw)

      # Every site that puts an element's key on a finding is exercised here, and
      # the codes are enumerated rather than counted so that a site dropped
      # from the fixture stops this test rather than passing a lower bound.
      # Read off lib/ rather than remembered: seventeen sites carry a key, and
      # these are all of them - the unknown type, the invalid
      # key with a usable key and the duplicate of it, a condition that does
      # not parse, a missing field, a template refused as source and one
      # refused because it is not source, a heading level, a button's
      # outcome, style, validates and writes, a question's required, format and pattern, an
      # empty variant, and a variant candidate that buries what follows it.
      assert Enum.frequencies(Enum.map(raised, & &1.code)) == %{
               "document.unknown_type" => 1,
               "document.invalid_key" => 15,
               "document.duplicate_key" => 1,
               "document.invalid_condition" => 1,
               "document.missing_field" => 1,
               "document.invalid_template" => 2,
               "document.level_out_of_range" => 1,
               "document.invalid_outcome" => 1,
               "document.invalid_style" => 1,
               "document.invalid_validates" => 1,
               "document.invalid_writes" => 1,
               "document.invalid_required" => 1,
               "document.unknown_format" => 1,
               "document.invalid_pattern" => 1,
               "document.empty_variant" => 1,
               "document.unreachable_variant_candidate" => 1
             }

      for finding <- raised do
        assert is_binary(finding.element_key) or is_nil(finding.element_key),
               "#{finding.code} carries element_key #{inspect(finding.element_key)}"
      end
    end

    # Sabotage: return `[]` from `missing_findings/3` and a button with no
    # outcome is admitted.
    test "a field the element's type requires" do
      [finding] =
        findings(document([%{"type" => "button", "key" => "account_continue", "label" => "Go"}]))

      assert finding.code == "document.missing_field"
      assert finding.field == "outcome"
      assert finding.element_key == "account_continue"
    end

    # Sabotage: widen the heading level guard to `level >= 1` and a level of 9
    # is admitted.
    test "a heading level outside 1 to 6" do
      [finding] =
        findings(
          document([
            %{"type" => "heading", "key" => "account_heading", "level" => 9, "text" => "Hi"}
          ])
        )

      assert finding.code == "document.level_out_of_range"
      assert finding.field == "level"
      assert finding.element_key == "account_heading"
    end

    # Sabotage: treat `Predicator.compile/1`'s `{:error, _}` as success and a
    # condition that does not parse is admitted.
    test "a condition that does not parse" do
      [finding] =
        findings(
          document([
            %{
              "type" => "text",
              "key" => "account_greeting",
              "condition" => "responses.first_name &&& ",
              "text" => "Hi"
            }
          ])
        )

      assert finding.code == "document.invalid_condition"
      assert finding.field == "condition"
      assert finding.element_key == "account_greeting"
      assert finding.message =~ "does not parse"
    end

    # Sabotage: restore the `meta[:line] - 1` arithmetic in Riddler.Template
    # by calling `Solid.parse/2` straight from compile/1 - validate/1 raises
    # out of the parser on a document admit/1 has already accepted, and the
    # match in findings/1 never runs.
    test "a template field the parser refuses without a place is a finding, not a raise" do
      raw = %{
        "schema_version" => 1,
        "screens" => [
          %{
            "key" => "a",
            "title" => "t",
            "nodes" => [
              %{"type" => "heading", "key" => "h", "level" => 1, "text" => "{% render %}"}
            ]
          }
        ]
      }

      assert %Document{} = Document.admit(raw)
      assert [finding] = findings(raw)
      assert finding.code == "document.invalid_template"
      assert finding.element_key == "h"
      assert finding.position == nil
      assert finding.message =~ "could not be parsed"
    end

    # Sabotage: drop `:label` from the document's template fields and a label
    # holding a refused construct compiles as literal text.
    test "a template field holding a construct outside the subset" do
      [finding] =
        findings(
          document([
            %{
              "type" => "text_question",
              "key" => "first_name",
              "label" => "{% include 'footer' %}"
            }
          ])
        )

      assert finding.code == "document.invalid_template"
      assert finding.field == "include"
      assert finding.element_key == "first_name"
      assert finding.message =~ "the label template is refused"
    end

    # Sabotage: drop the `responses.` anchor from the write path and a write
    # addressing a bare `plan` is admitted.
    test "a write that does not address a response or is not the constant form" do
      assert ["document.invalid_writes"] =
               codes(
                 document([
                   %{
                     "type" => "button",
                     "key" => "plan_business",
                     "label" => "Go",
                     "outcome" => "business_chosen",
                     "writes" => %{"plan" => ["const", "business"]}
                   }
                 ])
               )

      [finding] =
        findings(
          document([
            %{
              "type" => "button",
              "key" => "plan_business",
              "label" => "Go",
              "outcome" => "business_chosen",
              "writes" => %{"responses.plan" => "business"}
            }
          ])
        )

      assert finding.code == "document.invalid_writes"
      assert finding.field == "writes"
      assert finding.element_key == "plan_business"
    end

    # Sabotage: drop the membership check in `TextQuestion.validate/1` and a
    # misspelled format is admitted.
    test "a format name the package does not know" do
      [finding] =
        findings(
          document([
            %{
              "type" => "text_question",
              "key" => "email",
              "label" => "Work email",
              "format" => "e-mail"
            }
          ])
        )

      assert finding.code == "document.unknown_format"
      assert finding.field == "format"
      assert finding.element_key == "email"
    end

    # A `pattern` is an expression the author wrote and this package compiles,
    # exactly as a template field is, so one it cannot compile is a defect in
    # the document rather than something a visitor could be wrong about.
    #
    # Sabotage: dropped `pattern_findings/1` from `TextQuestion.validate/1` and
    # a question holding a response to "[0-9" validated clean, so this went red.
    test "a question's pattern that is not a regular expression this package can use" do
      [finding] =
        findings(
          document([
            %{
              "type" => "text_question",
              "key" => "card_last_four",
              "label" => "Last four digits",
              "format" => "pattern",
              "pattern" => "[0-9"
            }
          ])
        )

      assert finding.code == "document.invalid_pattern"
      assert finding.field == "pattern"
      assert finding.element_key == "card_last_four"
      assert finding.message =~ "[0-9"
    end

    # Not a string is not a regular expression either, and it is the same
    # defect under the same code: the question declares an expression nothing
    # can read.
    #
    # Sabotage: matched `pattern_findings/1` on `is_binary(pattern)` only, so a
    # pattern declared as the number 4 validated clean, and this went red.
    test "a question's pattern that is not a string at all is the same finding" do
      [finding] =
        findings(
          document([
            %{
              "type" => "text_question",
              "key" => "card_last_four",
              "label" => "Last four digits",
              "format" => "pattern",
              "pattern" => 4
            }
          ])
        )

      assert finding.code == "document.invalid_pattern"
      assert finding.field == "pattern"
      assert finding.element_key == "card_last_four"
      assert finding.message =~ "4"
    end

    # The control for the two above: a pattern that compiles is a question this
    # package can hold a response to, and it validates clean.
    #
    # Sabotage: made `pattern_findings/1` raise for every declared pattern; the
    # four-digit question carried a finding and this test went red.
    test "a question's pattern that compiles validates clean" do
      clean =
        document([
          %{
            "type" => "text_question",
            "key" => "card_last_four",
            "label" => "Last four digits",
            "format" => "pattern",
            "pattern" => "[0-9]{4}"
          }
        ])
        |> Document.admit()

      assert {:ok, ^clean} = Document.validate(clean)
    end

    # The narrowing, pinned so that it is not widened back by accident. The
    # check follows the format that reads the field, not the field: a question
    # that does not ask for the `pattern` format declares, in this record's
    # words, something nothing consults, and this version says nothing about
    # it. Both shapes are here because they fail differently if the guard goes:
    # no format at all, and another format that does not read a pattern.
    #
    # Sabotage: dropped the `format == "pattern"` guard from
    # `pattern_findings/1`, so the check keyed on the field alone; both
    # questions carried `document.invalid_pattern` and this test went red.
    test "an uncompilable pattern on a question that does not ask for that format is not a finding" do
      for format <- [%{}, %{"format" => "email"}] do
        raw =
          document([
            Map.merge(
              %{
                "type" => "text_question",
                "key" => "card_last_four",
                "label" => "Last four digits",
                "pattern" => "[0-9"
              },
              format
            )
          ])

        admitted = Document.admit(raw)

        assert {:ok, ^admitted} = Document.validate(admitted)
      end
    end

    # Sabotage: treat `{:ok, []}` as a variant with candidates and an empty
    # container is admitted.
    test "a variant with no candidates" do
      [finding] = findings(document([%{"type" => "variant", "key" => "notice", "nodes" => []}]))

      assert finding.code == "document.empty_variant"
      assert finding.field == "nodes"
      assert finding.element_key == "notice"
    end

    # Sabotage: drop the FIRST candidate instead of the last before the
    # unconditional check and the buried default goes unreported.
    test "an unconditional variant candidate that is not last" do
      [finding] =
        findings(
          document([
            %{
              "type" => "variant",
              "key" => "notice",
              "nodes" => [
                %{
                  "type" => "text",
                  "key" => "notice_default",
                  "text" => "We will charge the card on file."
                },
                %{
                  "type" => "text",
                  "key" => "notice_declined",
                  "condition" => "context.last_charge_status == 'declined'",
                  "text" => "Try another card."
                }
              ]
            }
          ])
        )

      assert finding.code == "document.unreachable_variant_candidate"
      assert finding.element_key == "notice"
      assert finding.message =~ "notice_default"
    end

    # Sabotage: stop recursing into a variant's candidates in
    # `node_findings/1` and a broken candidate is never checked.
    test "a candidate inside a variant, on the candidate's own key" do
      [finding] =
        findings(
          document([
            %{
              "type" => "variant",
              "key" => "notice",
              "nodes" => [
                %{"type" => "heading", "key" => "notice_default", "level" => 9, "text" => "Hi"}
              ]
            }
          ])
        )

      assert finding.code == "document.level_out_of_range"
      assert finding.element_key == "notice_default"
    end

    # The envelope and boolean shapes the record states. Each is checked only
    # where the document carries the field: the schema requires `screens` and
    # nothing else, so requiredness is not what these checks answer.

    # Sabotage: dropped the `when version in @schema_versions` clause of
    # `schema_version_findings/1` and every document in the suite raised a
    # finding about its own version, so this went red with most of the file
    # red beside it; then widened the remaining clause to `when
    # is_integer(version)` and a document declaring version 3 validated clean,
    # so this went red alone.
    test "a schema_version this package is not the runtime for" do
      raw =
        Map.put(
          document([%{"type" => "text", "key" => "account_intro", "text" => "Hi"}]),
          "schema_version",
          3
        )

      [finding] = findings(raw)

      assert finding.code == "document.invalid_schema_version"
      assert finding.field == "schema_version"
      assert finding.element_key == nil
      assert finding.message =~ "3"
    end

    # An id or a screen title that is not a string is not a document, so
    # neither is a finding: `validate/1` answers nothing about either, even on
    # a struct built by hand to carry one.
    #
    # Sabotage: restored the retired id check into `envelope_findings/1` and
    # the hand-built struct came back with a finding, so this went red.
    test "nothing about an id or a screen title, which admission holds to being strings" do
      raw =
        Map.put(
          document([%{"type" => "text", "key" => "account_intro", "text" => "Hi"}], %{
            "title" => 3
          }),
          "id",
          7
        )

      assert Document.admit(raw) == nil
      assert {:ok, _document} = Document.validate(hand_built(raw))
    end

    # Sabotage: widened `required_findings/1`'s match to `when not is_nil(required)`
    # and a question required by the string "yes" validated clean, so this went
    # red.
    test "a question's required that is not a boolean" do
      raw =
        document([
          %{
            "type" => "text_question",
            "key" => "email",
            "label" => "Work email",
            "required" => "yes"
          }
        ])

      [finding] = findings(raw)

      assert finding.code == "document.invalid_required"
      assert finding.field == "required"
      assert finding.element_key == "email"
      assert finding.message =~ "yes"
    end

    # Sabotage: dropped `validates_findings/1` from `Type.Button.validate/1`
    # and a button validating by the string "always" validated clean, so this
    # went red.
    test "a button's validates that is not a boolean" do
      raw =
        document([
          %{
            "type" => "button",
            "key" => "account_continue",
            "label" => "Continue",
            "outcome" => "account_submitted",
            "validates" => "always"
          }
        ])

      [finding] = findings(raw)

      assert finding.code == "document.invalid_validates"
      assert finding.field == "validates"
      assert finding.element_key == "account_continue"
      assert finding.message =~ "always"
    end

    # Sabotage: dropped `outcome_findings/1` from `Type.Button.validate/1` and
    # a button whose outcome is the number 1 validated clean, so this went red.
    test "a button's outcome that is not a string" do
      raw =
        document([
          %{"type" => "button", "key" => "account_continue", "label" => "Go", "outcome" => 1}
        ])

      [finding] = findings(raw)

      assert finding.code == "document.invalid_outcome"
      assert finding.field == "outcome"
      assert finding.element_key == "account_continue"
      assert finding.message =~ "not 1"
    end

    # Sabotage: widened the string clause of `outcome_findings/1` in
    # `Type.Button` to `is_binary(outcome) or is_boolean(outcome)`; the
    # boolean outcome validated clean and this went red.
    test "a button's outcome that is a boolean, a list or an object" do
      for outcome <- [true, ["account_submitted"], %{"name" => "account_submitted"}] do
        raw =
          document([
            %{
              "type" => "button",
              "key" => "account_continue",
              "label" => "Go",
              "outcome" => outcome
            }
          ])

        assert [%{code: "document.invalid_outcome", element_key: "account_continue"}] =
                 findings(raw),
               "#{inspect(outcome)} validated without the finding"
      end
    end

    # Sabotage: added a `{:ok, nil} -> []` clause to `outcome_findings/1` in
    # `Type.Button`; the null outcome validated clean and this went red.
    test "a button's outcome that is null, and only that finding" do
      raw =
        document([
          %{"type" => "button", "key" => "account_continue", "label" => "Go", "outcome" => nil}
        ])

      assert [%{code: "document.invalid_outcome", field: "outcome"}] = findings(raw)
    end

    # Sabotage: made the `:error` clause of `outcome_findings/1` in
    # `Type.Button` raise the finding too; the button with no outcome carried
    # it beside its missing_field and this went red.
    test "a button with no outcome is a missing field and not a wrong one" do
      raw = document([%{"type" => "button", "key" => "account_continue", "label" => "Go"}])

      assert ["document.missing_field"] = codes(raw)
    end

    # Sabotage: dropped `style_findings/1` from `Type.Button.validate/1` and a
    # button styled `1` validated clean, so this went red.
    test "a button's style that is not a string" do
      raw =
        document([
          %{
            "type" => "button",
            "key" => "account_continue",
            "label" => "Continue",
            "outcome" => "account_submitted",
            "style" => 1
          }
        ])

      [finding] = findings(raw)

      assert finding.code == "document.invalid_style"
      assert finding.field == "style"
      assert finding.element_key == "account_continue"
      assert finding.message =~ "1"
    end

    # Sabotage: dropped the `nil` clause of `schema_version_findings/1`,
    # `id_findings/1` and `title_findings/1`, so an absent field was refused
    # as a wrong one; the document that declares none of the three came back
    # with three findings and this went red, with the duplicate-key test red
    # beside it because its document declares none of them either. It is the
    # guard that keeps these checks about shape rather than about
    # requiredness, which the schema decides and this version leaves where it
    # found it.
    test "and refuses none of them for a document that declares them not at all" do
      raw = %{
        "screens" => [
          %{
            "key" => "account",
            "nodes" => [
              %{"type" => "text_question", "key" => "email", "label" => "Work email"},
              %{
                "type" => "button",
                "key" => "account_continue",
                "label" => "Continue",
                "outcome" => "account_submitted"
              }
            ]
          }
        ]
      }

      document = Document.admit(raw)

      assert document.schema_version == nil
      assert document.id == nil
      assert hd(document.screens).title == nil
      assert {:ok, ^document} = Document.validate(document)
    end

    # Sabotage: return only the first finding and the second reason is lost.
    test "and reports every reason at once" do
      codes =
        codes(
          document([
            %{"type" => "heading", "key" => "Account_Heading", "level" => 9, "text" => "Hi"}
          ])
        )

      assert "document.invalid_key" in codes
      assert "document.level_out_of_range" in codes
    end

    # Mutation: give Riddler.Finding a default position other than nil, or set
    # one on a document check - a refusal about the document itself, here a
    # heading level out of range and a key of the wrong form, is about data
    # rather than source text, so a position on it is a span pointing at
    # nothing.
    test "and gives a finding that is not about a template no source position" do
      findings =
        findings(
          document([
            %{"type" => "heading", "key" => "Account_Heading", "level" => 9, "text" => "Hi"}
          ])
        )

      assert findings != []
      assert Enum.all?(findings, &is_nil(&1.position))
    end

    # Mutation: drop `position: finding.position` from the re-wrap in
    # `refusals/3` - the document finding then names the line and the column
    # in its sentence and carries them nowhere, which is the whole thing the
    # field exists to stop. This goes through `admit/1` and then `validate/1`,
    # the door a host with a document comes through, rather than through
    # `Riddler.Template.compile/1`.
    test "and carries the position of a refused template through to the document finding" do
      [finding] =
        findings(
          document([
            %{
              "type" => "heading",
              "key" => "greeting",
              "level" => 1,
              "text" => "abc{% include 'footer' %}"
            }
          ])
        )

      assert finding.code == "document.invalid_template"
      assert finding.element_key == "greeting"
      assert finding.position == %{line: 1, column: 4}
      assert finding.message =~ "(line 1, column 4)"
    end

    # Mutation: drop `position: position` from `invalid_condition/3` and the
    # document finding names the line and the column in its sentence and
    # carries them nowhere; give `span/1` or the position itself the wrong
    # numbers and the two assertions disagree with each other. The second
    # condition is on two lines so that a position hard-coded to line 1
    # reddens this too. It goes through `admit/1` and then `validate/1`, the
    # door a host with a document comes through.
    test "and carries the position of a refused condition through to the document finding" do
      for {condition, position} <- [
            {"responses.first_name &&& ", %{line: 1, column: 24}},
            {"1 +\n2 &&&", %{line: 2, column: 5}}
          ] do
        [finding] =
          findings(
            document([
              %{
                "type" => "text",
                "key" => "account_greeting",
                "condition" => condition,
                "text" => "Hi"
              }
            ])
          )

        assert finding.code == "document.invalid_condition"
        assert finding.element_key == "account_greeting"
        assert finding.position == position
        assert finding.message =~ "(line #{position.line}, column #{position.column})"
      end
    end

    # The other half of the same field, and the control for the test above: a
    # condition that is not a string never reached the parser, so there is no
    # place for the finding to carry and its sentence names none.
    #
    # Mutation: give `Riddler.Finding` a default position other than nil, or
    # pass anything but `nil` from the non-string clause of
    # `condition_findings/2`, and this reddens.
    #
    # `admit/1` answers `nil` for a condition that is not a string, so the
    # struct is built by hand.
    test "and gives a condition that never reached the parser no source position" do
      [finding] =
        hand_built_findings(
          document([
            %{"type" => "text", "key" => "account_greeting", "condition" => 42, "text" => "Hi"}
          ])
        )

      assert finding.code == "document.invalid_condition"
      assert finding.position == nil
      refute finding.message =~ "line"
      refute finding.message =~ "column"
    end

    # A pattern this package cannot compile names no place either, and that is
    # decided rather than dropped: the regular expression compiler answers a
    # byte offset into the anchored expression `compile_pattern/1` builds, and
    # that offset does not point at the defect, so there is no line and column
    # to carry. The comment above `compile_pattern/1` in
    # `Riddler.Screens.Compilers` records what was run.
    #
    # Mutation: put a position on the `document.invalid_pattern` finding in
    # `Riddler.Screens.Type.TextQuestion`, or name a place in its sentence,
    # and this reddens.
    test "and gives a pattern it cannot compile no source position" do
      [finding] =
        findings(
          document([
            %{
              "type" => "text_question",
              "key" => "card_last_four",
              "label" => "Last four digits",
              "format" => "pattern",
              "pattern" => "[0-9"
            }
          ])
        )

      assert finding.code == "document.invalid_pattern"
      assert finding.position == nil
      refute finding.message =~ "line"
      refute finding.message =~ "column"
    end
  end

  # Each button a screen can show raises its own outcome, so a client handed
  # the screen can tell which one the visitor pressed from the outcome alone.
  describe "validate/1 and two buttons raising one outcome" do
    defp button(key, outcome, overrides \\ %{}) do
      Map.merge(
        %{"type" => "button", "key" => key, "label" => "Go", "outcome" => outcome},
        overrides
      )
    end

    defp variant(key, candidates, overrides \\ %{}) do
      Map.merge(%{"type" => "variant", "key" => key, "nodes" => candidates}, overrides)
    end

    # Sabotage: made outcome_findings/1 answer [] always; the two buttons were
    # admitted and this test went red.
    test "refuses two buttons a screen shows together, on the later button" do
      [finding] =
        findings(
          document([
            button("account_create", "account_submitted"),
            button("account_create_again", "account_submitted")
          ])
        )

      assert finding.code == "document.duplicate_outcome"
      assert finding.field == "outcome"
      assert finding.element_key == "account_create_again"
      assert finding.message =~ ~s("account_submitted")
      assert finding.message =~ ~s("account_create")
      assert finding.message =~ ~s("account")
    end

    # Sabotage: skipped a button that carries a condition in buttons_under/1;
    # the two conditioned buttons were admitted and this test went red.
    test "still compares two buttons each behind its own condition" do
      assert ["document.duplicate_outcome"] =
               codes(
                 document([
                   button("plan_business", "plan_chosen", %{
                     "condition" => "context.variant == 'a'"
                   }),
                   button("plan_personal", "plan_chosen", %{
                     "condition" => "context.variant == 'b'"
                   })
                 ])
               )
    end

    # Sabotage: compared the buttons under one element with each other as well
    # as with the buttons under other elements; the two candidates were refused
    # and this test went red.
    test "admits two buttons in different candidates of one variant, nested or not" do
      flat =
        document([
          variant("plan_offer", [
            button("plan_business", "plan_chosen", %{"condition" => "context.variant == 'a'"}),
            button("plan_personal", "plan_chosen")
          ])
        ])

      nested =
        document([
          variant("plan_offer", [
            variant(
              "plan_offer_test",
              [
                button("plan_business", "plan_chosen", %{"condition" => "context.variant == 'a'"}),
                button("plan_team", "plan_chosen")
              ],
              %{"condition" => "context.in_test == true"}
            ),
            button("plan_personal", "plan_chosen")
          ])
        ])

      assert {:ok, _document} = flat |> Document.admit() |> Document.validate()
      assert {:ok, _document} = nested |> Document.admit() |> Document.validate()
    end

    # Sabotage: read only a screen's own buttons in buttons_under/1, not a
    # variant's candidates; the button beside the variant was admitted and
    # this test went red.
    test "refuses a button beside a variant raising the outcome of one of its candidates" do
      [finding] =
        findings(
          document([
            variant("plan_offer", [
              button("plan_business", "plan_chosen", %{"condition" => "context.variant == 'a'"}),
              button("plan_personal", "plan_skipped")
            ]),
            button("plan_default", "plan_chosen")
          ])
        )

      assert {finding.code, finding.element_key} == {"document.duplicate_outcome", "plan_default"}
      assert finding.message =~ ~s("plan_business")
    end

    # Sabotage: kept the outcomes seen across every screen of the document
    # rather than per screen; the second screen's button was refused and this
    # test went red.
    test "compares the buttons of one screen only" do
      raw = %{
        "schema_version" => 1,
        "id" => "edoc_signup_screens",
        "screens" => [
          screen([button("account_next", "went_on")]),
          screen([button("plan_next", "went_on")], %{"key" => "plan"})
        ]
      }

      assert {:ok, _document} = raw |> Document.admit() |> Document.validate()
    end

    # Sabotage: named the latest earlier button rather than the first in the
    # message (Map.put for Map.put_new); the third button's message named the
    # second and this test went red.
    test "raises one finding per repeating button, each naming the first button" do
      [second, third] =
        findings(
          document([
            button("plan_business", "plan_chosen"),
            button("plan_personal", "plan_chosen"),
            button("plan_team", "plan_chosen")
          ])
        )

      assert {second.element_key, third.element_key} == {"plan_personal", "plan_team"}
      assert third.message =~ ~s("plan_business")
      refute third.message =~ ~s("plan_personal")
    end

    # Sabotage: dropped the is_binary guard in buttons_under/1; the two
    # buttons whose outcome is a number were compared and a duplicate_outcome
    # joined their two invalid_outcome findings, and this test went red.
    test "compares only outcomes that are strings, after the screen's other findings" do
      numbered =
        document([
          button("plan_business", "plan_chosen", %{"outcome" => 5}),
          button("plan_personal", "plan_chosen", %{"outcome" => 5})
        ])

      assert [
               %{code: "document.invalid_outcome", element_key: "plan_business"},
               %{code: "document.invalid_outcome", element_key: "plan_personal"}
             ] = findings(numbered)

      assert ["document.missing_field", "document.duplicate_outcome"] =
               codes(
                 document([
                   button("plan_business", "plan_chosen"),
                   button("plan_personal", "plan_chosen"),
                   %{"type" => "heading", "key" => "plan_heading", "text" => "Plans"}
                 ])
               )
    end

    # Sabotage: in Document.screen_findings/2, moved the screen's duplicate
    # pass (Document's own private outcome_findings/1) ahead of the element
    # findings; the duplicate_outcome came first and this went red.
    test "an outcome that is not a string is refused before the screen's duplicates" do
      assert [
               "document.invalid_outcome",
               "document.duplicate_outcome"
             ] =
               codes(
                 document([
                   button("plan_business", "plan_chosen"),
                   button("plan_personal", "plan_chosen"),
                   button("plan_team", "plan_chosen", %{"outcome" => 3})
                 ])
               )
    end
  end

  # JSON does not tell `1.0` from `1`, so a version written with no fractional
  # part is read as its integer at admission, and validation and resolution
  # both see the integer. A version with a fractional part is not an integer
  # to the schema and stays not a document. The assertions use `===` because
  # `1.0 == 1` holds in Elixir and would let the float through unnoticed.
  describe "a schema_version written with no fractional part" do
    # Sabotage: made `admit/1` carry the `schema_version` as written rather
    # than through `integral/1`; the version came back as 1.0, the `=== 1`
    # assertion failed, and this went red.
    test "is version 1 when it is 1.0, and validates with no finding" do
      document = Document.admit(Map.put(document([text_node()]), "schema_version", 1.0))

      assert document.schema_version === 1
      assert {:ok, ^document} = Document.validate(document)
    end

    # Sabotage: made `integral/1` return a float with no fractional part as
    # written; the resolved version came back as 1.0 and this went red.
    test "resolves as the integer it was admitted as" do
      document = Document.admit(Map.put(document([text_node()]), "schema_version", 1.0))

      assert {:ok, resolved} =
               Riddler.Screens.resolve(document, %{"context" => %{}, "responses" => %{}})

      assert resolved.schema_version === 1
    end

    # Sabotage: made `admit/1` carry the `schema_version` as written; the
    # message named 3.0 and this went red.
    test "is read as its integer when it is not this version, and refused naming the integer" do
      [finding] = findings(Map.put(document([text_node()]), "schema_version", 3.0))

      assert finding.code == "document.invalid_schema_version"
      assert finding.message =~ "not 3"
      refute finding.message =~ "3.0"
    end

    # Sabotage: made the float clause of `of_type?/2` count every float as an
    # integer; 1.5 was admitted and this went red.
    test "is not a document when the version carries a fractional part" do
      assert Document.admit(Map.put(document([text_node()]), "schema_version", 1.5)) == nil
    end
  end

  defp text_node, do: %{"type" => "text", "key" => "account_intro", "text" => "Hi"}
end
