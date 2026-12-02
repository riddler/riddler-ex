defmodule Riddler.Screens.LayoutTest do
  use ExUnit.Case, async: true

  alias Riddler.Journey
  alias Riddler.Screens
  alias Riddler.Screens.Document
  alias Riddler.Screens.Registry

  doctest Riddler.Screens.Type.Group
  doctest Riddler.Screens.Type.Row

  defp raw(elements, version) do
    children = if version == 2, do: "elements", else: "nodes"

    %{
      "schema_version" => version,
      "id" => "edoc_signup_screens",
      "screens" => [
        %{"key" => "account", "title" => "Create your account", children => elements}
      ]
    }
  end

  defp document(elements, version \\ 2), do: Document.admit(raw(elements, version))

  defp findings(elements, version \\ 2) do
    case Document.validate(document(elements, version)) do
      {:ok, _document} -> []
      {:error, findings} -> Enum.map(findings, &{&1.code, &1.element_key, &1.field})
    end
  end

  defp group(key, elements, extra \\ %{}),
    do: Map.merge(%{"type" => "group", "key" => key, "elements" => elements}, extra)

  defp row(key, elements, extra \\ %{}),
    do: Map.merge(%{"type" => "row", "key" => key, "elements" => elements}, extra)

  defp variant(key, elements, extra \\ %{}),
    do: Map.merge(%{"type" => "variant", "key" => key, "elements" => elements}, extra)

  defp text(key, extra \\ %{}),
    do: Map.merge(%{"type" => "text", "key" => key, "text" => "Pick a plan."}, extra)

  defp question(key, extra),
    do:
      Map.merge(
        %{"type" => "text_question", "key" => key, "label" => "Work email"},
        extra
      )

  defp root(context, responses \\ %{}), do: %{"context" => context, "responses" => responses}

  # A screen status for a client whose sets hold group and row, which is
  # handed the tree.
  defp tree_status, do: {:screen, "account", %{"supports" => ["riddler.screens/2"]}}

  defp resolved(elements, root) do
    {:ok, screen, diagnostics} = Screens.resolve_screen(document(elements), "account", root)
    {screen.elements, diagnostics}
  end

  defp schema(path) do
    path |> File.read!() |> Jason.decode!() |> ExJsonSchema.Schema.resolve()
  end

  describe "the registry" do
    # Sabotage: answered `fetch/2` from the full registry at every version;
    # version 1 knew group and row and this test went red.
    test "knows group and row in a version 2 document only" do
      assert {:ok, Riddler.Screens.Type.Group} = Registry.fetch("group", 2)
      assert {:ok, Riddler.Screens.Type.Row} = Registry.fetch("row", 2)
      assert Registry.fetch("group", 1) == :error
      assert Registry.fetch("row", nil) == :error
      assert Registry.types(1) == Registry.types() -- ["group", "row"]
      assert Registry.types(2) == Registry.types()
    end
  end

  describe "admission of a group and a row" do
    # Sabotage: dropped :style from the group's optional fields; the admitted
    # group carried no style and this test went red.
    test "carries the fields each names and drops spacing and breakpoints" do
      elements = [
        group(
          "plan_card",
          [
            row("plan_row", [question("work_email", %{"weight" => 2})], %{
              "align" => "center",
              "justify" => "space_between",
              "gap" => 8,
              "breakpoint" => "small"
            })
          ],
          %{"title" => "Your plan", "style" => "card", "padding" => 4}
        )
      ]

      assert findings(elements) == []

      [screen] = document(elements).screens

      assert [
               %{
                 type: "group",
                 key: "plan_card",
                 title: "Your plan",
                 style: "card",
                 elements: [
                   %{
                     type: "row",
                     key: "plan_row",
                     align: "center",
                     justify: "space_between",
                     elements: [%{key: "work_email", weight: 2}]
                   } = admitted_row
                 ]
               } = admitted_group
             ] = screen.elements

      refute Map.has_key?(admitted_group, :padding)
      refute Map.has_key?(admitted_row, :gap)
      refute Map.has_key?(admitted_row, :breakpoint)
    end

    # Sabotage: made `missing_findings/3` skip the group type; the group with
    # no elements raised nothing and this test went red.
    test "a container with no elements is missing them, and one with an empty list is admitted" do
      assert findings([%{"type" => "group", "key" => "plan_card"}]) ==
               [{"document.missing_field", "plan_card", "elements"}]

      assert findings([%{"type" => "row", "key" => "plan_row"}]) ==
               [{"document.missing_field", "plan_row", "elements"}]

      assert findings([group("plan_card", []), row("plan_row", [])]) == []
    end

    # Sabotage: dropped :elements from the group's required fields; the
    # group's nodes were no longer refused and this test went red.
    test "a group or a row spelling its children nodes in a version 2 document is refused by that key" do
      elements = [
        %{"type" => "group", "key" => "plan_card", "nodes" => [text("plan_note")]},
        %{"type" => "row", "key" => "plan_row", "nodes" => []}
      ]

      assert findings(elements) == [
               {"document.other_version_spelling", "plan_card", "nodes"},
               {"document.other_version_spelling", "plan_row", "nodes"}
             ]
    end

    # Sabotage: made `every_key/1` read the keys on a screen's own list only;
    # the key repeated inside the row was not reported and this test went red.
    test "every key under a group or a row is unique across the document" do
      elements = [
        text("plan_note"),
        group("plan_card", [row("plan_row", [text("plan_note")])])
      ]

      assert findings(elements) == [{"document.duplicate_key", "plan_note", "key"}]
    end

    # Sabotage: removed :title from the template fields; the refused title
    # raised nothing and this test went red.
    test "a group's title is a template held to the subset" do
      assert [{"document.invalid_template", "plan_card", _field}] =
               findings([group("plan_card", [text("plan_note")], %{"title" => "{% if x %}"})])
    end

    # Sabotage: admitted an integer style in the group's validate/1; the
    # numeric style raised nothing and this test went red.
    test "a group's style is an open hint, and one that is not a string is an invalid style" do
      assert findings([group("plan_card", [text("plan_note")], %{"style" => "outlined"})]) == []

      assert findings([group("plan_card", [text("plan_note")], %{"style" => 2})]) ==
               [{"document.invalid_style", "plan_card", "style"}]
    end

    # Sabotage: added "space_around" to the justify members; that justify was
    # admitted and this test went red.
    test "a row's align and justify are closed sets" do
      for align <- ["start", "center", "end", "stretch"],
          justify <- ["start", "center", "end", "space_between"] do
        assert findings([row("plan_row", [], %{"align" => align, "justify" => justify})]) == []
      end

      for {field, value} <- [
            {"justify", "space_around"},
            {"justify", "spaceBetween"},
            {"justify", "stretch"},
            {"align", "middle"},
            {"align", 1},
            {"align", nil}
          ] do
        assert findings([row("plan_row", [], %{field => value})]) ==
                 [{"document.invalid_hint", "plan_row", field}],
               inspect({field, value})
      end
    end

    # Sabotage: answered `Registry.fetch/2` from the full registry at every
    # version; the version 1 group was admitted as a group and this test went
    # red.
    test "a group or a row in a version 1 document is an unknown type, and nothing under it is read" do
      elements = [
        %{"type" => "group", "key" => "plan_card", "nodes" => [%{"type" => "carousel"}]},
        %{"type" => "row", "key" => "plan_row", "nodes" => []}
      ]

      document = document(elements, 1)
      assert [%{type: "group"} = admitted, %{type: "row"}] = hd(document.screens).elements
      refute Map.has_key?(admitted, :elements)

      {:error, [group_finding, row_finding]} = Document.validate(document)

      assert {group_finding.code, group_finding.element_key} ==
               {"document.unknown_type", "plan_card"}

      assert {row_finding.code, row_finding.element_key} == {"document.unknown_type", "plan_row"}
      assert group_finding.message =~ Enum.join(Registry.types(1), ", ")
      refute group_finding.message =~ Enum.join(Registry.types(2), ", ")
    end
  end

  describe "the three layout constraints" do
    # Sabotage (the bead's required one): admitted any nesting by making
    # `row_in_row_findings/3` answer []; the inner row was admitted and this
    # test went red.
    test "a row inside a row is refused by name, on the inner row" do
      elements = [row("plan_row", [row("plan_inner_row", [text("plan_note")])])]

      assert findings(elements) == [{"document.row_in_row", "plan_inner_row", "type"}]
    end

    # Sabotage: made `inner/2` answer a variant's candidates a place off any
    # row; the row candidate was admitted and this test went red.
    test "a row that is the candidate of a variant on a row's list is a row in a row" do
      elements = [
        row("plan_row", [
          variant("plan_choice", [
            row("plan_inner_row", [], %{"condition" => "context.wide == true"}),
            text("plan_note")
          ])
        ])
      ]

      assert findings(elements) == [{"document.row_in_row", "plan_inner_row", "type"}]
    end

    # Sabotage: carried the row flag through a group in `inner/2`; the row
    # inside the group was refused and this test went red.
    test "a row inside a group inside a row is not a row's child" do
      assert findings([row("plan_row", [group("plan_card", [row("plan_inner_row", [])])])]) == []
    end

    # Sabotage: set the depth cap to 4; the row at depth 4 was admitted and
    # this test went red.
    test "a container at depth 4 is too deep, once on its path, and is not also a row in a row" do
      deepest = row("plan_deep_row", [group("plan_deeper_card", [row("plan_deepest_row", [])])])

      elements = [
        group("plan_card", [
          row("plan_row", [
            group("plan_inner_card", [deepest])
          ])
        ])
      ]

      assert findings(elements) == [{"document.container_too_deep", "plan_deep_row", "type"}]
    end

    # Sabotage: counted a variant as a container in `inner/2`; the row at
    # depth 3 under a variant was refused and this test went red.
    test "a variant counts for nothing toward the depth" do
      elements = [
        group("plan_card", [
          variant("plan_choice", [
            group("plan_inner_card", [
              variant("plan_inner_choice", [row("plan_row", [text("plan_note")])])
            ])
          ])
        ])
      ]

      assert findings(elements) == []
    end

    # Sabotage: checked a weight's value wherever it sits; the weight on the
    # screen's own text was an invalid hint and this test went red.
    test "a weight off a row's child is refused, and its value is not checked" do
      assert findings([text("plan_note", %{"weight" => 0})]) ==
               [{"document.weight_outside_row", "plan_note", "weight"}]

      assert findings([group("plan_card", [text("plan_note", %{"weight" => 1})])]) ==
               [{"document.weight_outside_row", "plan_note", "weight"}]

      assert findings([row("plan_row", [], %{"weight" => 1})]) ==
               [{"document.weight_outside_row", "plan_row", "weight"}]
    end

    # Sabotage: answered the variant itself as a row's child in
    # `layout_findings/3`; the weight on the variant was admitted and this test
    # went red.
    test "a weight on a variant on a row's list is outside a row, and on its candidate is admitted" do
      on_variant = [
        row("plan_row", [variant("plan_choice", [text("plan_note")], %{"weight" => 1})])
      ]

      assert findings(on_variant) == [{"document.weight_outside_row", "plan_choice", "weight"}]

      on_candidate = [
        row("plan_row", [variant("plan_choice", [text("plan_note", %{"weight" => 1.5})])])
      ]

      assert findings(on_candidate) == []

      on_screen_candidate = [variant("plan_choice", [text("plan_note", %{"weight" => 1})])]

      assert findings(on_screen_candidate) ==
               [{"document.weight_outside_row", "plan_note", "weight"}]
    end

    # Sabotage: admitted a weight of zero in `weight_findings/3`; that weight
    # raised nothing and this test went red.
    test "a row's child's weight is a number above zero" do
      for weight <- [1, 2.5, 0.1] do
        assert findings([row("plan_row", [text("plan_note", %{"weight" => weight})])]) == []
      end

      for weight <- [0, -1, "1", nil, true] do
        assert findings([row("plan_row", [text("plan_note", %{"weight" => weight})])]) ==
                 [{"document.invalid_hint", "plan_note", "weight"}],
               inspect(weight)
      end
    end

    # Sabotage: carried `weight` at admit on every element in
    # `admit_weight/2`; the weight off a row's child reached the resolved and
    # presented screen and this test went red.
    test "an unvalidated document carries no weight off a row's child, at admit, resolution or presentation" do
      elements = [
        text("plan_note", %{"weight" => 1}),
        group("plan_card", [text("plan_card_note", %{"weight" => 1})]),
        row("plan_row", [
          variant("plan_choice", [text("plan_choice_note", %{"weight" => 2})], %{"weight" => 3})
        ])
      ]

      [screen] = document(elements).screens

      assert [
               plain,
               %{elements: [in_group]},
               %{elements: [%{elements: [%{weight: 2}]} = on_row]}
             ] = screen.elements

      for element <- [plain, in_group, on_row] do
        refute Map.has_key?(element, :weight), element.key
      end

      {resolved, _diagnostics} = resolved(elements, root(%{}))

      assert [
               plain,
               %{elements: [in_group]},
               %{elements: [%{key: "plan_choice_note", weight: 2}]}
             ] = resolved

      for element <- [plain, in_group] do
        assert Map.keys(element) |> Enum.sort() == [:key, :text, :type], element.key
      end

      {:ok, answer} = Journey.present(document(elements), tree_status(), root(%{}))

      assert [
               %{"key" => "plan_note"} = presented_plain,
               %{"elements" => [presented_in_group]},
               %{"elements" => [%{"key" => "plan_choice_note", "weight" => 2}]}
             ] = answer["screen"]["elements"]

      refute Map.has_key?(presented_plain, "weight")
      refute Map.has_key?(presented_in_group, "weight")
      refute Map.has_key?(presented_plain, "weight_outside_row")
    end

    # Sabotage: admitted `weight` at every version in `common_fields/1`; the
    # version 1 weight was refused and this test went red.
    test "a version 1 document drops a weight with no finding" do
      document = document([text("plan_note", %{"weight" => 0})], 1)

      assert {:ok, _document} = Document.validate(document)
      refute Map.has_key?(hd(hd(document.screens).elements), :weight)
    end
  end

  describe "resolution" do
    # Sabotage: resolved a group as a variant in `present/3`; the group
    # collapsed to its first child and this test went red.
    test "keeps a shown group and row where the document wrote them, with their shown children" do
      elements = [
        text("plan_intro"),
        group(
          "plan_card",
          [
            row(
              "plan_row",
              [
                question("work_email", %{"weight" => 1, "checks" => []}),
                text("plan_hidden", %{"condition" => "context.trial == true"})
              ],
              %{"align" => "start"}
            )
          ],
          %{"title" => "Hello {{ context.tenant_name }}", "style" => "card"}
        )
      ]

      {elements, diagnostics} =
        resolved(elements, root(%{"tenant_name" => "Acme", "trial" => false}))

      assert [
               %{key: "plan_intro"},
               %{
                 type: "group",
                 key: "plan_card",
                 title: "Hello Acme",
                 style: "card",
                 elements: [
                   %{
                     type: "row",
                     key: "plan_row",
                     align: "start",
                     elements: [%{key: "work_email", weight: 1} = shown_question]
                   }
                 ]
               }
             ] = elements

      refute Map.has_key?(shown_question, :checks)
      assert diagnostics == %{missing_variables: [], undecidable_conditions: []}
    end

    # Sabotage: answered a container with no shown child as itself, empty; the
    # empty group was presented and this test went red.
    test "a container none of whose children is shown is absent, unreported, its title unrendered" do
      elements = [
        group(
          "plan_card",
          [
            text("plan_hidden", %{"condition" => "context.trial == true"}),
            row("plan_row", [])
          ],
          %{"title" => "Hello {{ context.tenant_name }}"}
        )
      ]

      assert resolved(elements, root(%{"trial" => false})) ==
               {[], %{missing_variables: [], undecidable_conditions: []}}
    end

    # Sabotage: resolved a hidden container's children anyway in `shown/3`;
    # the condition under it was reported and this test went red.
    test "a hidden container hides its subtree, and nothing under it is evaluated or reported" do
      elements = [
        group(
          "plan_card",
          [text("plan_note", %{"condition" => "context.missing.deeply == 1"})],
          %{"condition" => "context.age > 1", "title" => "{{ context.tenant_name }}"}
        )
      ]

      assert resolved(elements, root(%{})) ==
               {[],
                %{
                  missing_variables: [],
                  undecidable_conditions: [%{key: "plan_card", condition: "context.age > 1"}]
                }}
    end

    # Sabotage: put the title's variables after its children's in
    # `container/4`; the order came back reversed and this test went red.
    test "a group's title reports its variables before its children's, in document order" do
      elements = [
        group("plan_card", [text("plan_note", %{"text" => "{{ context.plan_name }}"})], %{
          "title" => "{{ context.tenant_name }}"
        })
      ]

      {_elements, diagnostics} = resolved(elements, root(%{}))

      assert diagnostics.missing_variables == [
               %{key: "plan_card", variable: "context.tenant_name"},
               %{key: "plan_note", variable: "context.plan_name"}
             ]
    end

    # Sabotage: resolved a group or a row as a variant in `present/3`; the
    # winning group collapsed to its first child and this test went red.
    test "a variant puts its winning group in its place, and its winner on a row's list" do
      elements = [
        variant("plan_choice", [
          group(
            "plan_card",
            [text("plan_note", %{"text" => "{{ context.tenant_name }}"})],
            %{"condition" => "context.trial == true"}
          ),
          text("plan_default")
        ]),
        row("plan_row", [
          variant("plan_inner_choice", [
            text("plan_wide", %{"condition" => "context.trial == true", "weight" => 2}),
            text("plan_narrow")
          ])
        ])
      ]

      {elements, _diagnostics} =
        resolved(elements, root(%{"trial" => true, "tenant_name" => "Acme"}))

      assert [
               %{type: "group", key: "plan_card", elements: [%{key: "plan_note", text: "Acme"}]},
               %{type: "row", key: "plan_row", elements: [%{key: "plan_wide", weight: 2}]}
             ] = elements

      refute Map.has_key?(hd(elements), :condition)
    end
  end

  describe "the presented answer" do
    # Sabotage: dropped "group" from the presented-answer schema's types; a
    # group with no elements validated and this test went red.
    test "carries the tree, and validates against the presented-answer schema" do
      schema = schema("priv/schemas/presented-answer.schema.json")

      elements = [
        group(
          "plan_card",
          [row("plan_row", [question("work_email", %{"weight" => 1})], %{"justify" => "end"})],
          %{"title" => "Your plan", "style" => "card"}
        ),
        %{"type" => "button", "key" => "plan_next", "label" => "Next", "outcome" => "next"}
      ]

      {:ok, answer} = Journey.present(document(elements), tree_status(), root(%{}))

      assert [
               %{
                 "type" => "group",
                 "title" => "Your plan",
                 "elements" => [
                   %{
                     "type" => "row",
                     "justify" => "end",
                     "elements" => [%{"key" => "work_email", "weight" => 1}]
                   } = presented_row
                 ]
               } = presented_group,
               %{"type" => "button"}
             ] = answer["screen"]["elements"]

      assert answer["moves"] == %{"outcomes" => ["next"], "back" => false}
      assert ExJsonSchema.Validator.valid?(schema, answer)

      at = fn elements -> put_in(answer, ["screen", "elements"], elements) end

      for broken <- [
            Map.put(presented_group, "elements", []),
            Map.delete(presented_group, "elements"),
            Map.put(presented_group, "title", 1),
            Map.put(presented_row, "justify", "space_around"),
            Map.put(presented_row, "align", "middle"),
            Map.put(presented_row, "elements", [%{"type" => "text", "key" => "x", "weight" => 0}])
          ] do
        refute ExJsonSchema.Validator.valid?(schema, at.([broken])), inspect(broken)
      end
    end

    # Sabotage: admitted group in a version 1 document in `Registry.fetch/2`;
    # the version 1 screen presented a group and this test went red.
    test "a version 1 document presents a flat list, weight or not, as before" do
      version_one = %{
        "id" => "edoc_signup_screens",
        "screens" => [
          %{
            "key" => "account",
            "title" => "Create your account",
            "nodes" => [
              text("plan_note", %{"weight" => 1}),
              %{"type" => "group", "key" => "plan_card", "nodes" => [text("plan_inner")]}
            ]
          }
        ]
      }

      {:ok, answer} = Journey.present(Document.admit(version_one), tree_status(), root(%{}))

      assert answer["screen"]["elements"] == [
               %{"type" => "text", "key" => "plan_note", "text" => "Pick a plan."},
               %{"type" => "group", "key" => "plan_card"}
             ]

      # A group in a version 1 document is a type that version does not
      # know, so a client naming no set is refused it, never handed its
      # children.
      assert Journey.present(Document.admit(version_one), {:screen, "account"}, root(%{})) ==
               {:ok, %{"state" => "waiting", "reason" => "unsupported_elements"}}
    end
  end
end
