defmodule Riddler.Screens.Registry do
  @moduledoc """
  The element types this version of the runtime knows, by the name a document
  spells them with.

  A document's `type` is an open string: the schema does not enumerate the
  types, so a host may carry a document holding a type through a validator
  older than that type without having it rejected on the way. This registry
  is the other half of that rule. It does enumerate them, so a type it does
  not know is refused here, loudly, naming the type and the element - never an
  element quietly passed through as though the runtime had understood it.

  The types are `heading`, `text`, `image`, `divider`, `link`,
  `text_question`, `choice_question`, `boolean_question`, `secret_question`,
  `button` and `variant`, and the two containers that survive resolution,
  `group` and `row`. The two containers are types of a version 2 document
  only: a document read as version 1 knows the other eleven, and a `group` or
  a `row` in it is a type that version does not know.

      iex> Riddler.Screens.Registry.types()
      ["boolean_question", "button", "choice_question", "divider", "group", "heading", "image", "link", "row", "secret_question", "text", "text_question", "variant"]

      iex> Riddler.Screens.Registry.fetch("heading")
      {:ok, Riddler.Screens.Type.Heading}

      iex> Riddler.Screens.Registry.fetch("carousel")
      :error
  """

  alias Riddler.Screens.Type

  @types %{
    "boolean_question" => Type.BooleanQuestion,
    "button" => Type.Button,
    "choice_question" => Type.ChoiceQuestion,
    "divider" => Type.Divider,
    "group" => Type.Group,
    "heading" => Type.Heading,
    "image" => Type.Image,
    "link" => Type.Link,
    "row" => Type.Row,
    "secret_question" => Type.SecretQuestion,
    "text" => Type.Text,
    "text_question" => Type.TextQuestion,
    "variant" => Type.Variant
  }

  # The types a version 2 document may carry and a version 1 document may
  # not: the containers that survive resolution. A document declaring no
  # version is version 1.
  @version_two_only ["group", "row"]

  @doc """
  The module implementing `type`, or `:error` when this version has no such
  type.
  """
  @spec fetch(term()) :: {:ok, module()} | :error
  def fetch(type) when is_binary(type), do: Map.fetch(@types, type)
  def fetch(_type), do: :error

  @doc """
  Every type name this version knows, sorted.
  """
  @spec types() :: [String.t()]
  def types, do: @types |> Map.keys() |> Enum.sort()

  # The module implementing `type` in a document read at `version`, where only
  # a version 2 document knows `group` and `row`. A version this package does
  # not implement knows what version 1 knows. No part of the package's
  # surface.
  @doc false
  @spec fetch(term(), term()) :: {:ok, module()} | :error
  def fetch(type, 2), do: fetch(type)
  def fetch(type, _version) when type in @version_two_only, do: :error
  def fetch(type, _version), do: fetch(type)

  # Every type name a document read at `version` knows, sorted. No part of the
  # package's surface.
  @doc false
  @spec types(term()) :: [String.t()]
  def types(2), do: types()
  def types(_version), do: types() -- @version_two_only

  # Whether a type is one of the two containers that survive resolution. No
  # part of the package's surface.
  @doc false
  @spec layout?(term()) :: boolean()
  def layout?(type), do: type in @version_two_only
end
