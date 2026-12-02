defmodule Riddler.Screens.LayoutValidationTest do
  use ExUnit.Case, async: true

  alias Riddler.Journey
  alias Riddler.Screens
  alias Riddler.Screens.Document

  # What reads a screen's elements reads them through a `group` and a `row`:
  # response validation, the per-button opt-out, `document.duplicate_outcome`
  # and the outcomes in a presented answer's moves, as the amendment to
  # docs/adr/0002-element-document.md headed "`group` and `row`, containers
  # that survive resolution" and its companion in
  # docs/adr/0005-journey-presented-as-data.md headed "a presented screen's
  # elements are a tree" decide.

  defp raw(elements) do
    %{
      "schema_version" => 2,
      "id" => "edoc_signup_screens",
      "screens" => [
        %{"key" => "account", "title" => "Create your account", "elements" => elements}
      ]
    }
  end

  defp document(elements), do: Document.admit(raw(elements))

  defp group(key, elements), do: %{"type" => "group", "key" => key, "elements" => elements}
  defp row(key, elements), do: %{"type" => "row", "key" => key, "elements" => elements}
  defp variant(key, elements), do: %{"type" => "variant", "key" => key, "elements" => elements}

  defp question(key, extra \\ %{}),
    do: Map.merge(%{"type" => "text_question", "key" => key, "label" => key}, extra)

  defp button(key, outcome, extra \\ %{}),
    do:
      Map.merge(
        %{"type" => "button", "key" => key, "label" => "Continue", "outcome" => outcome},
        extra
      )

  defp validated(elements, responses, pressed \\ nil) do
    root = %{"context" => %{"plan" => %{"max_seats" => 5}}, "responses" => responses}

    case Screens.validate_screen(document(elements), "account", root, pressed) do
      :ok -> :ok
      {:error, findings} -> Enum.map(findings, &{&1.code, &1.element_key, &1.field})
    end
  end

  defp document_findings(elements) do
    case Document.validate(document(elements)) do
      {:ok, _document} -> []
      {:error, findings} -> Enum.map(findings, &{&1.code, &1.element_key, &1.field})
    end
  end

  @too_many_seats %{
    "condition" => "responses.seats::integer <= context.plan.max_seats",
    "code" => "check.too_many_seats",
    "message" => "This plan takes fewer seats."
  }

  describe "response validation walks the shown tree" do
    # Sabotage: validated the screen's own list only; the questions inside
    # the group and the row raised nothing and this test went red.
    test "a required question inside a group, and one inside a row in a group, is validated" do
      elements = [
        group("account_card", [
          question("work_email", %{"required" => true}),
          row("name_row", [question("given_name", %{"required" => true})])
        ]),
        button("account_next", "account_created")
      ]

      assert validated(elements, %{}) == [
               {"response.required", "work_email", "required"},
               {"response.required", "given_name", "required"}
             ]

      assert validated(elements, %{"work_email" => "ada@example.com", "given_name" => "Ada"}) ==
               :ok
    end

    # Sabotage: validated the screen's own list only; the format inside the
    # row raised nothing and this test went red.
    test "a format on a question inside a row is held to it" do
      elements = [row("email_row", [question("work_email", %{"format" => "email"})])]

      assert validated(elements, %{"work_email" => "ada"}) ==
               [{"response.format", "work_email", "format"}]
    end

    # Sabotage: validated the screen's own list only; the check on the
    # question in the row was never evaluated and this test went red.
    test "a check on a question inside a row is evaluated" do
      elements = [
        row("plan_row", [
          question("seats", %{"format" => "integer", "checks" => [@too_many_seats]})
        ])
      ]

      assert validated(elements, %{"seats" => "9"}) ==
               [{"check.too_many_seats", "seats", "checks"}]

      assert validated(elements, %{"seats" => "3"}) == :ok
    end

    # Sabotage: validated the screen's own list only; the moved question
    # raised nothing and this test went red.
    test "moving a question into a row changes no response, no condition and no finding" do
      email = question("work_email", %{"required" => true, "format" => "email"})

      seats =
        question("seats", %{
          "format" => "integer",
          "condition" => "responses.work_email != ''",
          "checks" => [@too_many_seats]
        })

      flat = [email, seats, button("account_next", "account_created")]

      moved = [
        row("plan_row", [email]),
        group("seats_card", [seats]),
        button("account_next", "account_created")
      ]

      for responses <- [
            %{},
            %{"work_email" => "ada"},
            %{"work_email" => "ada@example.com", "seats" => "9"},
            %{"work_email" => "ada@example.com", "seats" => "3"}
          ] do
        assert validated(moved, responses) == validated(flat, responses)
      end

      assert validated(moved, %{"work_email" => "ada@example.com", "seats" => "9"}) ==
               [{"check.too_many_seats", "seats", "checks"}]
    end

    # Sabotage: looked the pressed button up on the screen's own list only;
    # the back button in the row was not found, its `validates` was not read
    # and this test went red.
    test "a pressed button's validates is read wherever the button sits" do
      elements = [
        question("work_email", %{"required" => true}),
        row("nav_row", [
          button("account_back", "went_back", %{"validates" => false}),
          button("account_next", "account_created")
        ])
      ]

      assert validated(elements, %{}, "account_back") == :ok

      assert validated(elements, %{}, "account_next") ==
               [{"response.required", "work_email", "required"}]
    end
  end

  describe "document.duplicate_outcome reads through containers" do
    # Sabotage: walked a group's and a row's children as a variant's arms;
    # the two buttons under one group were never compared and this test went
    # red.
    test "two buttons under one group, or under one row, raising one outcome are refused" do
      assert document_findings([
               group("nav_card", [
                 button("account_next", "account_created"),
                 button("account_next_again", "account_created")
               ])
             ]) == [{"document.duplicate_outcome", "account_next_again", "outcome"}]

      assert document_findings([
               row("nav_row", [
                 button("account_next", "account_created"),
                 group("more", [button("account_next_again", "account_created")])
               ])
             ]) == [{"document.duplicate_outcome", "account_next_again", "outcome"}]
    end

    # Sabotage: walked a variant's candidates as a group's children, without
    # the exemption; the two arms of the variant were compared and this test
    # went red.
    test "buttons in two arms of one variant inside a row are exempt" do
      assert document_findings([
               row("nav_row", [
                 variant("next_choice", [
                   button("account_next_trial", "account_created", %{
                     "condition" => "context.trial == true"
                   }),
                   group("paid_card", [button("account_next_paid", "account_created")])
                 ])
               ])
             ]) == []
    end

    # Sabotage: walked a group's and a row's children as a variant's arms;
    # the two buttons in the one group were not compared and this test went
    # red.
    test "two buttons in one group that is a variant's candidate are compared" do
      assert document_findings([
               variant("next_choice", [
                 group("paid_card", [
                   button("account_next", "account_created"),
                   button("account_next_again", "account_created")
                 ])
               ])
             ]) == [{"document.duplicate_outcome", "account_next_again", "outcome"}]
    end

    # Sabotage: named the latest earlier button raising the outcome instead
    # of the first; the third button's finding named the second and this test
    # went red.
    test "each repeating button is one finding naming the first button raising the outcome" do
      elements = [
        row("nav_row", [button("account_next", "account_created")]),
        group("nav_card", [button("account_next_again", "account_created")]),
        button("account_next_thrice", "account_created")
      ]

      {:error, findings} = Document.validate(document(elements))

      assert Enum.map(findings, &{&1.element_key, &1.message}) == [
               {"account_next_again",
                ~s(the outcome "account_created" is raised by the button "account_next" too, and the screen "account" can show both; each button a screen can show raises its own outcome)},
               {"account_next_thrice",
                ~s(the outcome "account_created" is raised by the button "account_next" too, and the screen "account" can show both; each button a screen can show raises its own outcome)}
             ]
    end
  end

  describe "the outcomes in a presented answer's moves" do
    # Sabotage: read the outcomes from the screen's own list only; the
    # buttons inside the row and the group were missing and this test went
    # red.
    test "lists every shown button depth-first, in document order" do
      elements = [
        question("work_email"),
        row("nav_row", [
          button("account_back", "went_back", %{"validates" => false}),
          group("nav_card", [
            button("account_next", "account_created"),
            button("account_skip", "skipped", %{"condition" => "context.skippable == true"})
          ])
        ]),
        button("account_help", "help_asked")
      ]

      {:ok, answer} =
        Journey.present(
          document(elements),
          {:screen, "account"},
          %{"context" => %{"skippable" => false}, "responses" => %{}}
        )

      assert answer["moves"]["outcomes"] == ["went_back", "account_created", "help_asked"]
    end
  end
end
