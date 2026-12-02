defmodule Riddler.Encoding do
  @moduledoc false

  # The one encoder: a term put into the data form JSON can carry. Structs
  # become maps, atom keys become strings, and atom values other than `true`,
  # `false` and `nil` become strings. Nothing else is touched - a string, a
  # number and a list come back as themselves.
  #
  # It is shared rather than copied because two callers need the same rules:
  # the corpus runner, which compares an answer against the JSON a case
  # states, and `Riddler.Journey`, whose answer is that data form itself. Two
  # copies would let the corpus hold a runtime to a form the package does not
  # answer in.
  #
  # Every atom key is written as its own name, so the data form spells a
  # screen's children `"elements"` and a finding's element `"element_key"`,
  # as the admitted and resolved structs do, whatever version the document
  # was written at.

  @doc false
  @spec to_data(term()) :: term()
  def to_data(struct) when is_struct(struct), do: struct |> Map.from_struct() |> to_data()

  def to_data(map) when is_map(map),
    do: Map.new(map, fn {key, value} -> {key(key), to_data(value)} end)

  def to_data(list) when is_list(list), do: Enum.map(list, &to_data/1)
  def to_data(value) when value in [nil, true, false], do: value
  def to_data(atom) when is_atom(atom), do: Atom.to_string(atom)
  def to_data(value), do: value

  defp key(key) when is_atom(key), do: Atom.to_string(key)
  defp key(key), do: key

  # The canonical byte form of a value in the data form: keys sorted, two
  # spaces of indent, one trailing newline, each scalar as the JSON library
  # writes it. `Riddler.Corpus.canonical/1` is this function, so the bytes a
  # corpus file is held to and the bytes a presented screen's hash is taken
  # over are written by one function rather than two.
  @doc false
  @spec canonical(term()) :: String.t()
  def canonical(value), do: IO.iodata_to_binary([layout(value, ""), "\n"])

  defp layout(map, _indent) when map_size(map) == 0, do: "{}"

  defp layout(map, indent) when is_map(map) do
    inner = indent <> "  "

    entries =
      map
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map_intersperse(",\n", fn key ->
        [inner, JSON.encode!(key), ": ", layout(Map.fetch!(map, key), inner)]
      end)

    ["{\n", entries, "\n", indent, "}"]
  end

  defp layout([], _indent), do: "[]"

  defp layout(list, indent) when is_list(list) do
    inner = indent <> "  "
    entries = Enum.map_intersperse(list, ",\n", fn value -> [inner, layout(value, inner)] end)

    ["[\n", entries, "\n", indent, "]"]
  end

  defp layout(value, _indent), do: JSON.encode!(value)

  # The hash of a value in the data form: the SHA-256 digest of its
  # canonical byte form, as 64 lowercase hexadecimal digits.
  @doc false
  @spec hash(term()) :: String.t()
  def hash(value), do: :sha256 |> :crypto.hash(canonical(value)) |> Base.encode16(case: :lower)
end
