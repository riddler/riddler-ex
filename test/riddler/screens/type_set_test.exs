defmodule Riddler.Screens.TypeSetTest do
  use ExUnit.Case, async: true

  alias Riddler.Corpus
  alias Riddler.Corpus.TestKinds.Library
  alias Riddler.Journey
  alias Riddler.Screens
  alias Riddler.Screens.Document

  # Sets a call cannot read, each a host's code mistake: the call raises
  # ArgumentError naming the set rather than reading it.

  defmodule BadName do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library_kinds"
    def types, do: %{}
    def schema(_type), do: %{}
  end

  defmodule CoreOwner do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "riddler.kinds/1"
    def types, do: %{}
    def schema(_type), do: %{}
  end

  defmodule RegistryClash do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library.clash/1"
    def types, do: %{"heading" => Riddler.Corpus.TestKinds.BranchPicker}
    def schema(_type), do: %{}
  end

  defmodule SameName do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library.kinds/1"
    def types, do: %{"card_preview" => Riddler.Corpus.TestKinds.BranchPicker}
    def schema(_type), do: %{}
  end

  defmodule SameType do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library.more_kinds/1"
    def types, do: %{"branch_picker" => Riddler.Corpus.TestKinds.BranchPicker}
    def schema(_type), do: %{}
  end

  defmodule TypesNotAMap do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library.listed/1"
    def types, do: [{"card_preview", Riddler.Corpus.TestKinds.BranchPicker}]
    def schema(_type), do: %{}
  end

  defmodule BadTypeName do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library.shouting/1"
    def types, do: %{"CardPreview" => Riddler.Corpus.TestKinds.BranchPicker}
    def schema(_type), do: %{}
  end

  # A kind whose module names `elements` among its fields: a kind is a leaf,
  # so what is written under that name is not read.
  defmodule Holder do
    @behaviour Riddler.Screens.Type
    def fields, do: %{required: [:label], optional: [:elements]}
    def validate(_element), do: []
  end

  defmodule HolderSet do
    @behaviour Riddler.Screens.TypeSet
    def name, do: "library.holders/1"
    def types, do: %{"card_shelf" => Holder}
    def schema(_type), do: %{}
  end

  defp document(elements) do
    Document.admit(
      %{
        "schema_version" => 2,
        "id" => "patron_registration",
        "screens" => [
          %{"key" => "branch_choice", "title" => "Your library", "elements" => elements}
        ]
      },
      sets: [Library]
    )
  end

  defp raw(elements) do
    %{
      "schema_version" => 2,
      "id" => "patron_registration",
      "screens" => [
        %{"key" => "branch_choice", "title" => "Your library", "elements" => elements}
      ]
    }
  end

  @picker %{"type" => "branch_picker", "key" => "home_branch", "label" => "Your home branch"}

  describe "a set the call cannot read" do
    # Sabotage: dropped the name shape check; nothing was raised and this
    # test went red.
    test "raises ArgumentError for a name not of the shape <host>.<name>/<n>" do
      assert_raise ArgumentError, ~r/BadName/, fn -> Document.admit(raw([]), sets: [BadName]) end
    end

    # Sabotage: dropped the owner check; nothing was raised and this test went red.
    test "raises ArgumentError for a set owned by riddler" do
      assert_raise ArgumentError, ~r/owned by riddler/, fn ->
        Document.admit(raw([]), sets: [CoreOwner])
      end
    end

    # Sabotage: dropped the registry check; nothing was raised and this test
    # went red.
    test "raises ArgumentError for a set naming a type the registry knows" do
      assert_raise ArgumentError, ~r/registry already knows/, fn ->
        Document.validate(Document.admit(raw([])), sets: [RegistryClash])
      end
    end

    # Sabotage: dropped the duplicate name check; nothing was raised and this
    # test went red.
    test "raises ArgumentError for two sets of one name" do
      assert_raise ArgumentError, ~r/as another set passed/, fn ->
        Document.admit(raw([]), sets: [Library, SameName])
      end
    end

    # Sabotage: dropped the duplicate type check; nothing was raised and this
    # test went red.
    test "raises ArgumentError for two sets naming one type" do
      assert_raise ArgumentError, ~r/as another set passed/, fn ->
        Screens.resolve(document([@picker]), %{}, sets: [Library, SameType])
      end
    end

    # Sabotage: dropped the map check on types/0; a BadMapError was raised in
    # its place and this test went red. And again with the type name shape
    # check dropped; nothing was raised and it went red.
    test "raises ArgumentError for types that are not a map, and a type name out of shape" do
      assert_raise ArgumentError, ~r/not a map/, fn ->
        Document.admit(raw([]), sets: [TypesNotAMap])
      end

      assert_raise ArgumentError, ~r/not in the shape/, fn ->
        Document.admit(raw([]), sets: [BadTypeName])
      end
    end

    # Sabotage: called name/0 on whatever was passed; the string raised its
    # own ArgumentError, not the one naming it as no type set, and this test
    # went red.
    test "raises ArgumentError for a set that is not a module, and sets that are not a list" do
      assert_raise ArgumentError, ~r/not a type set/, fn ->
        Document.admit(raw([]), sets: ["library.kinds/1"])
      end

      assert_raise ArgumentError, ~r/a list of set modules/, fn ->
        Document.admit(raw([]), sets: Library)
      end

      assert_raise ArgumentError, ~r/a keyword list/, fn -> Document.admit(raw([]), %{}) end
    end

    # Sabotage: made present/3 take the "sets" list without reading each set;
    # nothing was raised and this test went red.
    test "raises in present/3 for a set it cannot read, inside a list" do
      assert_raise ArgumentError, ~r/owned by riddler/, fn ->
        Journey.present(
          document([@picker]),
          {:screen, "branch_choice", %{"sets" => [CoreOwner]}},
          %{}
        )
      end
    end

    # Sabotage: made admit/2 answer an atom rather than nil for a value that
    # is not a document; this test went red.
    test "raises nothing for any document a visitor's call can produce" do
      assert Document.admit("not a document", sets: [Library]) == nil

      assert {:error, _findings} =
               Document.validate(document([%{"type" => "Branch Picker"}]), sets: [Library])
    end
  end

  describe "a host's kind" do
    # Sabotage: kept `:elements` among a kind's fields; the shelf's children
    # were admitted under it and this test went red.
    test "is a leaf: elements its module names are not read" do
      doc =
        Document.admit(
          raw([
            %{
              "type" => "card_shelf",
              "key" => "new_cards",
              "label" => "New cards",
              "elements" => [%{"type" => "carousel", "key" => "card_photos"}]
            }
          ]),
          sets: [HolderSet]
        )

      assert [%{type: "card_shelf", key: "new_cards", label: "New cards"} = shelf] =
               hd(doc.screens).elements

      refute Map.has_key?(shelf, :elements)
      assert {:ok, ^doc} = Document.validate(doc, sets: [HolderSet])
    end

    # Sabotage: kept the passed sets in a :persistent_term a call passed no
    # set read; the validation passed no set knew the kind and this test went
    # red.
    test "is known in the call passed its set and in no other" do
      admitted = document([@picker])
      assert {:ok, _document} = Document.validate(admitted, sets: [Library])

      assert {:error, [%{code: "document.unknown_type", element_key: "home_branch"}]} =
               Document.validate(admitted)

      assert [%{type: "branch_picker"} = bare] =
               hd(Document.admit(raw([@picker])).screens).elements

      refute Map.has_key?(bare, :label)
    end

    # Sabotage: named only the registry's types in the message; this test
    # went red.
    test "is named among the types an unknown type's message lists" do
      {:error, [finding]} =
        Document.validate(document([%{"type" => "card_slot", "key" => "card_slot"}]),
          sets: [Library]
        )

      assert finding.code == "document.unknown_type"
      assert finding.message =~ "branch_picker, button"
    end
  end

  describe "a call passed no set" do
    # Every document the corpus carries, admitted, validated, resolved and
    # presented with an empty `sets` and with none, answers the same: the
    # option's absence is its empty value, and the existing corpus cases pin
    # that value to what the package answered before.
    #
    # Sabotage: made present/3 refuse a "sets" that is an empty list; the
    # presents with an empty list and with none differed and this test went
    # red.
    test "answers as with an empty sets option, for every corpus document" do
      for path <- Corpus.case_files(),
          %{"input" => %{"document" => raw} = input} <- Corpus.cases(path),
          is_nil(input["sets"]) do
        admitted = Document.admit(raw)
        assert admitted == Document.admit(raw, sets: [])

        if admitted do
          assert Document.validate(admitted) == Document.validate(admitted, sets: [])
          root = input["root"] || %{}
          assert Screens.resolve(admitted, root) == Screens.resolve(admitted, root, sets: [])

          for %{key: key} <- admitted.screens, is_binary(key) do
            assert Journey.present(admitted, {:screen, key}, root) ==
                     Journey.present(admitted, {:screen, key, %{"sets" => []}}, root)
          end
        end
      end
    end
  end
end
