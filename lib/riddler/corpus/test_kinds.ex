# The one fixed test type set a corpus case names, the same in every runtime
# so that a case can state what admission, resolution and presenting answer
# for a host's own kind, as the test access modules are for a
# `journey.check` case. It is not public surface: `Riddler.Corpus` hands it
# over by the name a case gives it.
#
# `library` is the set named `library.kinds/1`, holding one kind,
# `branch_picker`: an element carrying a `label`, which it requires, and a
# `region`, which it may carry. Its own check raises `document.invalid_hint`,
# its `field` `"region"`, for a `region` that is not a string, and nothing
# else. Its module names `required` and `format` among its fields too, which
# a kind never carries: a case can state that response validation reads
# nothing for it.

defmodule Riddler.Corpus.TestKinds.Library do
  @moduledoc false
  @behaviour Riddler.Screens.TypeSet

  @impl true
  def name, do: "library.kinds/1"

  @impl true
  def types, do: %{"branch_picker" => Riddler.Corpus.TestKinds.BranchPicker}

  @impl true
  def schema("branch_picker") do
    %{
      "type" => "object",
      "required" => ["type", "key", "label"],
      "properties" => %{
        "type" => %{"const" => "branch_picker"},
        "key" => %{"type" => "string"},
        "label" => %{"type" => "string"},
        "region" => %{"type" => "string"}
      }
    }
  end
end

defmodule Riddler.Corpus.TestKinds.BranchPicker do
  @moduledoc false
  @behaviour Riddler.Screens.Type

  alias Riddler.Finding

  @impl true
  def fields, do: %{required: [:label], optional: [:region, :required, :format]}

  @impl true
  def validate(%{region: region} = element) when not is_binary(region) do
    [
      %Finding{
        code: "document.invalid_hint",
        message: "a branch picker's region is a string, not #{inspect(region)}",
        field: "region",
        element_key: Finding.element_key(element[:key])
      }
    ]
  end

  def validate(_element), do: []
end
