defmodule Riddler.Screens.Type.Group do
  @moduledoc """
  A titled, vertical run of elements: a container that survives resolution.

  A group's `elements` are its children, shown one after another in the
  order the document writes them, as a screen's are. `title` is a template in
  the subset `Riddler.Template` admits, rendered as a text's `text` is, and
  names what the children have in common. `style` is a hint a renderer owns:
  `card` asks for the group to be drawn as a card and `plain` for no frame,
  any other string is passed through, and one that is not a string is
  `document.invalid_style`. A renderer may ignore it.

  Unlike a `variant`, a shown group is in the resolved screen where the
  document wrote it, carrying its shown children; one none of whose children
  is shown is absent. A group is a type of a version 2 document only.

      iex> node = %{type: "group", key: "name_card", title: "Name on your card", style: "card", elements: [
      ...>   %{type: "text", key: "name_card_note", text: "As it appears on your proof of address."}
      ...> ]}
      iex> Riddler.Screens.Type.Group.validate(node)
      []

      iex> [finding] = Riddler.Screens.Type.Group.validate(%{type: "group", key: "name_card", elements: [], style: 2})
      iex> {finding.code, finding.field}
      {"document.invalid_style", "style"}
  """

  @behaviour Riddler.Screens.Type

  alias Riddler.Finding

  @impl true
  def fields, do: %{required: [:elements], optional: [:title, :style]}

  @impl true
  def validate(node) do
    case Map.fetch(node, :style) do
      {:ok, style} when is_binary(style) ->
        []

      {:ok, style} ->
        [
          %Finding{
            code: "document.invalid_style",
            message:
              "a style is the name a renderer looks up, a string, not #{inspect(style)}; which names there are is the renderer's",
            field: "style",
            element_key: Finding.element_key(node[:key])
          }
        ]

      :error ->
        []
    end
  end
end
