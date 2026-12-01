defmodule Riddler.Screens.Type.Row do
  @moduledoc """
  Elements side by side, where there is room: a container that survives
  resolution.

  A row's `elements` are its children, in the order the visitor reads them.
  `align` places the children across the row, one of `start`, `center`, `end`
  and `stretch`; `justify` places them along it, one of `start`, `center`,
  `end` and `space_between`. Both sets are closed: a value that is there and
  is not one of its set's members, a string or not, is
  `document.invalid_hint`, its `field` the hint's name. A renderer may ignore
  either, and where there is no room for the children side by side it stacks
  them in the order written.

  A child of a row may carry `weight`, a number above zero, for its share of
  the row's length; `Riddler.Screens.Document` checks it, because whether an
  element is a row's child is the document's to say and not the element's.
  A row is not a row's child: `document.row_in_row`. A row is a type of a
  version 2 document only.

      iex> node = %{type: "row", key: "name_row", align: "start", justify: "space_between", elements: [
      ...>   %{type: "text_question", key: "given_name", label: "Given name", weight: 1}
      ...> ]}
      iex> Riddler.Screens.Type.Row.validate(node)
      []

      iex> [finding] = Riddler.Screens.Type.Row.validate(%{type: "row", key: "name_row", elements: [], justify: "space_around"})
      iex> {finding.code, finding.field}
      {"document.invalid_hint", "justify"}
  """

  @behaviour Riddler.Screens.Type

  alias Riddler.Finding

  # The members of the two closed sets, in snake case.
  @align ["start", "center", "end", "stretch"]
  @justify ["start", "center", "end", "space_between"]

  @impl true
  def fields, do: %{required: [:elements], optional: [:align, :justify]}

  @impl true
  def validate(node) do
    key = Finding.element_key(node[:key])
    hint_findings(node, :align, @align, key) ++ hint_findings(node, :justify, @justify, key)
  end

  # The members of each set, for the schemas that enumerate them. No part of
  # the package's surface.
  @doc false
  @spec members() :: %{align: [String.t()], justify: [String.t()]}
  def members, do: %{align: @align, justify: @justify}

  defp hint_findings(node, field, members, key) do
    case Map.fetch(node, field) do
      {:ok, value} ->
        if value in members do
          []
        else
          [
            %Finding{
              code: "document.invalid_hint",
              message: "#{field} is one of #{Enum.join(members, ", ")}, not #{inspect(value)}",
              field: Atom.to_string(field),
              element_key: key
            }
          ]
        end

      :error ->
        []
    end
  end
end
