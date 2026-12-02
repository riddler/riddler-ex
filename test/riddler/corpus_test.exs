defmodule Riddler.CorpusTest do
  @moduledoc """
  The conformance corpus, run against the implementation it was authored beside.

  Every case in `corpus/` is an input and the answer every runtime has to give
  for it. This file is what makes the corpus true of this runtime: it reads
  each case file, runs each case through the function its `capability` names,
  and compares the answer to the one the case states. A case the
  implementation does not satisfy is a red test, so the corpus can never drift
  into describing a runtime that does not exist.

  ## The one encoder

  A second runtime compares JSON, not Elixir terms, so every answer is put
  through one encoder before it is compared: structs become maps, atom keys
  become strings, and atom values other than `true`, `false` and `nil` become
  strings. Nothing else is touched - a rendered string, a number and a list
  come back as themselves. Findings are the one shaped exception: a finding is
  compared as `code`, `field` and `element_key` and never by its message, because
  the code is the stable thing a host switches on and the message is prose a
  second runtime is not obliged to reproduce word for word.

  The runner and that encoder are `Riddler.Corpus`, not this file, because the
  task that exports this corpus runs every case before it copies it out and
  has to run them the way this suite does.
  """

  use ExUnit.Case, async: true

  alias Riddler.Screens.Document

  @corpus_files [
    "corpus/screens/admit.json",
    "corpus/screens/resolve.json",
    "corpus/screens/validate_screen.json",
    "corpus/screens/seal_secrets.json",
    "corpus/templates/render.json",
    "corpus/journey/present.json",
    "corpus/journey/put_context.json",
    "corpus/journey/decode_submit.json",
    "corpus/journey/from_data.json",
    "corpus/journey/check.json",
    "corpus/journey/check_kind.json"
  ]

  @document_schema "priv/schemas/screen-document.schema.json"
  @case_schema "priv/schemas/corpus-case.schema.json"
  @presented_schema "priv/schemas/presented-answer.schema.json"
  @submit_schema "priv/schemas/submit.schema.json"
  @finding_schema "priv/schemas/finding.schema.json"
  @schemas [@document_schema, @case_schema, @presented_schema, @submit_schema, @finding_schema]
  @json_files @corpus_files ++ @schemas

  # test/fixtures/present-0.9.0.json is a verbatim copy of
  # corpus/journey/present.json at fde4a57, the commit tagged v0.9.0: every
  # presentation case riddler 0.9.0 carried, none naming a set, each stating
  # what 0.9.0 answered. Read here as a family of its own, so that a later
  # edit to the live corpus cannot loosen what a client naming no set is
  # handed for a document of that release's vocabulary.
  @previous_present "test/fixtures/present-0.9.0.json"
  @external_resource @previous_present

  for path <- @json_files do
    @external_resource path
  end

  # A second runtime vendors the corpus from a tag of this repository, so the
  # count is part of what this version pins: a case lost in a rebase is a case
  # a second runtime stops being held to, and nothing else would notice.
  @case_counts %{
    "corpus/screens/admit.json" => 285,
    "corpus/screens/resolve.json" => 86,
    "corpus/screens/validate_screen.json" => 108,
    "corpus/screens/seal_secrets.json" => 15,
    "corpus/templates/render.json" => 74,
    "corpus/journey/present.json" => 106,
    "corpus/journey/put_context.json" => 8,
    "corpus/journey/decode_submit.json" => 22,
    "corpus/journey/from_data.json" => 18,
    "corpus/journey/check.json" => 24,
    "corpus/journey/check_kind.json" => 14
  }

  @draft_7 "http://json-schema.org/draft-07/schema#"

  # The three spellings the vocabulary retired. They are named here, and only
  # here, so that the corpus can be held to not carrying them: a document
  # accepted under two spellings is a document authored under both. Naming them
  # as the data a guard checks against is the rule quoting itself, not a use of
  # them.
  @retired_spellings ["payload", "action", "answers"]

  # The escape hatch, as data rather than as an edit someone has to invent
  # under deadline. Each entry is a `{file, path, reason}` triple: the file the
  # string sits in, the dotted path the walk already computes for it, and why
  # that one string is allowed to carry a retired spelling. The walk drops a
  # hit whose file and path both match an entry, and nothing else.
  #
  # It is EMPTY, so it changes nothing today. It exists so that the first
  # person who meets the strictness described below has an edit to make that a
  # reviewer can read: one named string with a stated reason, never a quieter
  # match and never a respelled verb.
  @spelling_exemptions []

  describe "the corpus files themselves" do
    # Sabotage: re-indented corpus/templates/render.json with four spaces; the
    # file no longer matched its canonical form and this test went red.
    test "every corpus file and every schema is in the canonical form the emitter copies" do
      drift = Enum.reject(@json_files, fn path -> File.read!(path) == canonical(read(path)) end)

      assert drift == []
    end

    # Sabotage: renamed "capability" to "kind" in corpus/screens/admit.json;
    # the required-property check failed and this test went red.
    test "every corpus file satisfies the corpus case schema" do
      schema = resolved_schema(@case_schema)

      invalid =
        for path <- @corpus_files,
            {:error, errors} <- [ExJsonSchema.Validator.validate(schema, read(path))],
            do: {path, errors}

      assert invalid == []
    end

    # Sabotage: changed the $schema of the corpus case schema to the 2020-12
    # URL; resolving it raised the unsupported-version error and this test went
    # red.
    test "every schema names JSON Schema draft 7, the highest draft the validator knows" do
      for path <- @schemas do
        assert read(path)["$schema"] == @draft_7
        assert %ExJsonSchema.Schema.Root{} = resolved_schema(path)
      end
    end

    # Sabotage: deleted the liquid refusal case from corpus/templates/render.json;
    # that file's count was one short and this test went red.
    test "every corpus file holds the cases this version pins, each under its own name" do
      counts = Map.new(@corpus_files, fn path -> {path, length(cases(path))} end)

      assert counts == @case_counts

      repeated =
        @corpus_files
        |> Enum.map(fn path -> {path, repeated_names(path)} end)
        |> Enum.reject(fn {_path, names} -> names == [] end)

      assert repeated == []
    end

    # Sabotage: renamed the two "Liquid filter chain" cases; the substance was
    # no longer findable by name and this test went red.
    test "the four substances the 2019 corpus carried are present by name" do
      names = Enum.map(cases("corpus/screens/resolve.json"), & &1["name"])

      for substance <- ["Basic text:", "Include condition:", "Liquid filter chain:", "Variant:"] do
        assert Enum.any?(names, &String.starts_with?(&1, substance)),
               "no case in the resolve corpus names the substance #{inspect(substance)}"
      end
    end

    # A key was only ever half of it. A retired spelling names a thing just as
    # much when it is a value - a case name, a finding code, a field name, a
    # capability - as when it is a key, and a walk that reads keys only reports
    # a corpus clean while the spelling sits in the name of every case that
    # exercises it. This walk reads both, and a case name is not exempt: the
    # name is how a second runtime refers to the case, so it is vocabulary.
    #
    # Sabotage: put "action" back into the name of the first admission case in
    # corpus/screens/admit.json; the walk found it and this test went red.
    test "no corpus file and no schema carries a retired spelling, in a key or in any string value" do
      carried =
        for path <- @json_files,
            {at, string, word} <- retired_spellings_in(read(path), path),
            do: {path, at, word, string}

      assert carried == []
    end

    # The walk reads a list, so a file this list forgets is a file nothing holds
    # to the vocabulary rule - the failure mode of every guard that enumerates
    # its own inputs, and one assertion to close.
    #
    # Sabotage: dropped corpus/templates/render.json from @corpus_files; the
    # list no longer matched the tree and this test went red.
    test "the walk reads every corpus and schema file the repository carries" do
      on_disk = Path.wildcard("corpus/**/*.json") ++ Path.wildcard("priv/schemas/*.json")

      assert Enum.sort(on_disk) == Enum.sort(@json_files)
    end
  end

  describe "the retired-spelling walk" do
    # Whole words, because the rule retires three spellings and not every string
    # that contains their letters. A substring walk would report `transaction`
    # and `answer_options`, and a guard that cries wolf is a guard someone turns
    # off. The schema's own camelCase vocabulary is here for the same reason: it
    # is scanned like everything else, the case-boundary split below cuts it,
    # and the words it is cut into have to stay innocent.
    #
    # Sabotage: matched with String.contains?/2 instead of cutting the string
    # into words; `transaction` came back as a hit and this test went red.
    test "a word that merely contains a retired spelling is not a hit" do
      assert retired_spellings_in(%{"transaction" => "answer_options"}) == []

      assert retired_spellings_in(%{"additionalProperties" => false, "minItems" => 1}) == []
    end

    # The compound is the case a regular expression would have missed, and it is
    # the likelier one: a document that carried `on_action` carried the retired
    # vocabulary just as much as one that carried `action`.
    #
    # Sabotage: cut words on whitespace only, which is what `\b` amounts to for
    # an underscore; `on_action` stayed one word and this test went red.
    test "a compound identifier naming a retired spelling is a hit, key or value" do
      assert [{"nodes.0.on_action", "on_action", "action"}] =
               retired_spellings_in(%{"nodes" => [%{"on_action" => true}]})

      assert [{"expected.code", "button.on_action", "action"}] =
               retired_spellings_in(%{"expected" => %{"code" => "button.on_action"}})
    end

    # The camelCase compound is that same mistake in the idiom of the runtime
    # likeliest to make it: this corpus is emitted for a second implementation,
    # and that implementation's keys may well be camelCase. Cutting on the
    # lower-to-upper transition is what sees it, and the cut has to happen
    # before the downcase, which is the only thing that destroys the boundary.
    #
    # Sabotage: removed the case-boundary split from `words/1`; `onAction`
    # stayed one word and this test went red.
    test "a camelCase compound naming a retired spelling is a hit, key or value" do
      assert [{"nodes.0.onAction", "onAction", "action"}] =
               retired_spellings_in(%{"nodes" => [%{"onAction" => true}]})

      assert [{"expected.code", "actionType", "action"}] =
               retired_spellings_in(%{"expected" => %{"code" => "actionType"}})
    end

    # An acronym-led compound is the camelCase compound again, written with a
    # run of capitals in front: `UIAction` has no lower-to-upper transition
    # before its `Action`, so the first cut leaves it one word. A second cut
    # runs where a capital starts a word after a run of capitals, which is the
    # upper-to-upper boundary followed by a lower. A run of capitals with no
    # lower after it is not cut, so an acronym stays one word and the words
    # around it stay innocent.
    #
    # Sabotage: removed the upper-to-upper split from `words/1`; `UIAction`
    # stayed one word and this test went red.
    test "an acronym-led compound naming a retired spelling is a hit, key or value" do
      assert [{"nodes.0.UIAction", "UIAction", "action"}] =
               retired_spellings_in(%{"nodes" => [%{"UIAction" => true}]})

      assert [{"expected.code", "HTTPPayloads", "payload"}] =
               retired_spellings_in(%{"expected" => %{"code" => "HTTPPayloads"}})

      assert retired_spellings_in(%{"UITransaction" => "JSONSchema", "URL" => "SMSAnswer"}) ==
               []
    end

    # A possessive is cut at its apostrophe like any other character that is not
    # a letter or a digit, so `action's` is the word `action` and a hit. A
    # trailing `es` is deliberately not cut: none of the three retired spellings
    # forms its plural with it, so an `es` arm would catch no inflection of them
    # and could only reach a word the rule does not retire.
    #
    # Sabotage: let the word split keep an apostrophe inside a word; `action's`
    # stayed one word and the first assertion went red. And again with an arm in
    # `retired_spelling/1` cutting a trailing `es`; `actiones` came back as a hit
    # and the second assertion went red.
    test "a possessive is a hit and an -es ending is not cut" do
      assert [{"name", "the action's key", "action"}] =
               retired_spellings_in(%{"name" => "the action's key"})

      assert retired_spellings_in(%{"actiones" => "payloades"}) == []
    end

    # A plural names the thing its singular names, so a document that carried
    # `actions` carried the retired vocabulary. The hit is reported under the
    # retired spelling itself rather than under the inflection, because what
    # the author has to change is the word, not the `s`. The rule's own
    # `answers` is unaffected: its singular is `answer`, which is not retired,
    # so cutting one trailing `s` never reaches past the three spellings.
    #
    # Sabotage: dropped the plural arm from `retired_spelling/1`; `actions` and
    # `payloads` came back clean and this test went red.
    test "the plural of a retired spelling is a hit, reported under the spelling" do
      assert [{"actions", "actions", "action"}, {"actions", "payloads", "payload"}] =
               retired_spellings_in(%{"actions" => "payloads"})

      assert retired_spellings_in(%{"answer" => "options"}) == []
    end

    # The hatch the comment below describes, driven with an explicit list so
    # that what an entry would do is pinned without putting a real entry in
    # `@spelling_exemptions`, which is empty and stays empty until there is a
    # case for it. An entry exempts one file at one path: the same path in
    # another file, and another path in the same file, are still hits. A path
    # is compared whole and not as a prefix, which is the difference between
    # exempting one named string and exempting a subtree nobody reviewed: an
    # entry at `expected` must not carry `expected.code` with it.
    #
    # Sabotage: made `exempt?/3` compare the path only, ignoring the file; the
    # second assertion came back one hit short and this test went red. And
    # again with `exempt?/3` matching a path by String.starts_with?/2; the
    # prefix entry swallowed the longer path and this test went red.
    test "an exemption entry exempts exactly its file and its path, and nothing else" do
      value = %{"name" => "an action", "expected" => %{"code" => "on_action"}}
      exemptions = [{"corpus/screens/admit.json", "name", "a fixture, not a real entry"}]
      prefix = [{"corpus/screens/admit.json", "expected", "a fixture, not a real entry"}]

      assert [{"expected.code", "on_action", "action"}] =
               retired_spellings_in(value, "corpus/screens/admit.json", exemptions)

      assert [{"expected.code", "on_action", "action"}, {"name", "an action", "action"}] =
               retired_spellings_in(value, "corpus/screens/resolve.json", exemptions)

      assert [{"expected.code", "on_action", "action"}, {"name", "an action", "action"}] =
               retired_spellings_in(value, "corpus/screens/admit.json", [])

      assert [{"expected.code", "on_action", "action"}, {"name", "an action", "action"}] =
               retired_spellings_in(value, "corpus/screens/admit.json", prefix)
    end

    # What the walk CANNOT do, stated as a test so that nobody reads the guard
    # as cleverer than it is. The rule exempts ordinary English prose and the
    # verb "answers" above all, but inside a JSON string there is nothing to
    # tell the verb in a sentence from the noun that names a field - and a case
    # name, which the rule counts as vocabulary, is written as a sentence. So
    # the walk is deliberately stricter than the rule: every string is held to
    # the three spellings, prose included. The corpus carries no such prose
    # today, and if a case name ever needs the English verb, the way to allow it
    # is an entry in `@spelling_exemptions` naming that file and that path and
    # saying why - never a quieter match, and never respelling the verb.
    #
    # Sabotage: exempted any string carrying a space, on the theory that a space
    # means prose; the sentence came back clean and this test went red.
    test "prose is held to the rule too, the walk not being able to tell it apart" do
      assert [{"name", _sentence, "answers"}] =
               retired_spellings_in(%{
                 "name" => "a required question answers a finding when blank"
               })
    end
  end

  describe "the cases" do
    # Sabotage: made admit/1 answer nil for a document carrying metadata; the
    # fixture case came back unadmitted and this test went red.
    test "every admission case answers what the corpus states" do
      assert mismatches("corpus/screens/admit.json") == []
    end

    # Sabotage: handed a container's candidates to the walk reversed, so the
    # last match won; the three variant cases came back with the wrong candidate
    # and this test went red.
    test "every resolution case answers what the corpus states" do
      assert mismatches("corpus/screens/resolve.json") == []
    end

    # Sabotage: made an absent response count as answered rather than blank; the
    # unanswered cases came back :ok and this test went red.
    test "every response validation case answers what the corpus states" do
      assert mismatches("corpus/screens/validate_screen.json") == []
    end

    # Sabotage: made the runner's test sealer answer "test-sealed" for every
    # plaintext, without the count; the cases stating the count came back with
    # the bare handle and this test went red.
    test "every seal case answers what the corpus states" do
      assert mismatches("corpus/screens/seal_secrets.json") == []
    end

    # The capability string this version renamed is gone, not kept alive beside
    # the new one. The runner carries a clause per capability and no fallback,
    # so a case file naming a capability it does not carry raises where a case
    # would have run - and a corpus still naming the old string is a red run
    # rather than one that quietly passes under a compatibility clause nobody
    # decided to add. The name is the contract a second runtime dispatches on,
    # and two live names for one behavior is two contracts.
    #
    # Sabotage: added a `defp run("screens.validate_responses", input)` clause
    # to `Riddler.Corpus` delegating to the new one; the retired string ran the
    # case instead of raising and this test went red.
    test "the capability string this version retired is an unknown capability, not an alias" do
      path =
        Path.join(
          System.tmp_dir!(),
          "retired-capability-#{System.unique_integer([:positive])}.json"
        )

      File.write!(path, Riddler.Corpus.canonical(retired_capability_case()))
      on_exit(fn -> File.rm(path) end)

      assert_raise FunctionClauseError, fn -> Riddler.Corpus.mismatches(path) end
    end

    # Sabotage: added "cycle" to the template allowlist; the cycle refusal case
    # compiled and this test went red.
    test "every template case answers what the corpus states" do
      assert mismatches("corpus/templates/render.json") == []
    end

    # Sabotage: made `Riddler.Journey.present/3` answer the screen without its
    # diagnostics; the four screen cases came back short of them and this test
    # went red. And again with the runner's clause for a waiting status's info
    # removed; the waiting cases with info came back as the bare waiting state
    # and this test went red. And again with the runner's clause for a done
    # status's result removed; the done cases with a result came back as the
    # bare done state and this test went red.
    test "every journey presentation case answers what the corpus states" do
      assert mismatches("corpus/journey/present.json") == []
    end

    # The file itself, read without running a case: a screen case states a
    # hash exactly when its client names a set, so a second runtime is held to
    # the hash where it is owed and to its absence where it is not.
    #
    # Sabotage: removed the hash from one set-naming screen case; that case
    # was listed and this test went red. And again with a hash put on a
    # no-set screen case; that case was listed.
    test "every screen case states a hash exactly when its client names a set" do
      screen_cases =
        for %{"expected" => %{"state" => "screen"} = expected} = one <-
              cases("corpus/journey/present.json"),
            do: {one["name"], named_set?(one), Map.has_key?(expected, "hash")}

      assert Enum.any?(screen_cases, fn {_name, named, _hash} -> named end)
      assert Enum.any?(screen_cases, fn {_name, named, _hash} -> not named end)
      assert for({name, named, hash} <- screen_cases, named != hash, do: name) == []
    end

    # Sabotage: read naming no set as naming riddler.screens/2 in
    # `Riddler.Journey`; the cases of a client naming no set were handed the
    # tree and the journey presentation corpus went red, while this family
    # stayed green, since no case of 0.9.0's vocabulary writes a container.
    # And again with naming no set read as naming no type at all; every
    # screen case of this family came back as the unsupported_elements
    # refusal and this test went red. And again with the hash put on every
    # screen answer, a set named or not; every screen case of this family
    # came back carrying a "hash" 0.9.0's answer did not and this test went
    # red.
    test "every presentation case riddler 0.9.0 carried, its client naming no set, answers what 0.9.0 answered" do
      previous = cases(@previous_present)

      assert length(previous) == 80
      refute Enum.any?(previous, &match?(%{"input" => %{"opts" => %{"supports" => _}}}, &1))
      assert mismatches(@previous_present) == []
    end

    # Sabotage: made `Riddler.Journey.put_context/2` merge the new context into
    # the old; the withdrawn keys survived and this test went red.
    test "every journey context case answers what the corpus states" do
      assert mismatches("corpus/journey/put_context.json") == []
    end

    # Sabotage: made `Riddler.Journey.decode_submit/1` stop at the first
    # failing key; the cases stating two and three findings came back with one
    # and this test went red.
    test "every journey submit case answers what the corpus states" do
      assert mismatches("corpus/journey/decode_submit.json") == []
    end

    # Sabotage: dropped the byte_size check from
    # `Riddler.Journey.Scope.new/2`; the empty kind and empty id cases came
    # back as scopes and this test went red. And again with the runner's
    # "ok" key dropped from a scope it reads back; every case stating a scope
    # differed and this test went red.
    test "every journey scope case answers what the corpus states" do
      assert mismatches("corpus/journey/from_data.json") == []
    end

    # Sabotage: made `Riddler.Journey.Access.check/4` ignore member?/2's
    # answer; the cases of an actor outside the scope came back ok and this
    # test went red. And again with the runner's present operation no longer
    # mapped to :present; the cases presenting came back refused and it went
    # red.
    test "every journey access case answers what the corpus states" do
      assert mismatches("corpus/journey/check.json") == []
    end

    # Sabotage: made `Riddler.Journey.Access.check_kind/2` compare the kinds
    # case-insensitively; the case of an expected kind spelled Merchant came
    # back ok and this test went red.
    test "every journey scope kind case answers what the corpus states" do
      assert mismatches("corpus/journey/check_kind.json") == []
    end
  end

  describe "the screen document schema" do
    # Both directions: a case the corpus calls a document is one the schema
    # validates, and a case it calls no document is one the schema refuses.
    # The validity is bound by a generator rather than by a bare `valid = ...`,
    # which a comprehension reads as a filter too and which would drop every
    # value the schema refuses before the comparison ran.
    #
    # Sabotage: dropped "screens" from the schema's required list; the cases
    # that are not documents validated against it and this test went red. And
    # again with a draft case stating `"admitted": true` for a document whose
    # id is 7, which the schema refuses; this test went red on it, where the
    # filtering binding it replaces had skipped it.
    test "admits exactly the values the admission corpus calls documents" do
      schema = resolved_schema(@document_schema)

      disagreements =
        for %{"name" => name, "input" => input, "expected" => expected} <-
              cases("corpus/screens/admit.json"),
            valid <- [ExJsonSchema.Validator.valid?(schema, input["document"])],
            valid != expected["admitted"],
            do: {name, valid, expected["admitted"]}

      assert disagreements == []
    end

    # Sabotage: typed an element's key as an integer in the schema; every document
    # the corpus carries failed validation and this test went red.
    test "validates every document the rest of the corpus carries, resolved documents included" do
      schema = resolved_schema(@document_schema)

      invalid =
        for {name, document} <- every_document(),
            not ExJsonSchema.Validator.valid?(schema, document),
            do: {name, ExJsonSchema.Validator.validate(schema, document)}

      assert invalid == []
    end
  end

  describe "the presented answer schema" do
    # Every journey.present case is either a presented answer, which the schema
    # has to validate, or an error, which is no presented answer at all; a case
    # that is neither would be skipped by a filter, so the split is asserted.
    #
    # Sabotage: typed a screen's "title" as an integer in the schema; every
    # screen case failed validation and this test went red.
    test "validates every answer the journey presentation corpus states" do
      schema = resolved_schema(@presented_schema)
      expected = Enum.map(cases("corpus/journey/present.json"), &{&1["name"], &1["expected"]})

      {answers, errors} =
        Enum.split_with(expected, fn {_name, answer} -> Map.has_key?(answer, "state") end)

      assert Enum.all?(errors, fn {_name, answer} -> Map.keys(answer) == ["error"] end)

      assert Enum.map(answers, fn {_name, answer} -> answer["state"] end)
             |> Enum.uniq()
             |> Enum.sort() ==
               ["done", "screen", "waiting"]

      invalid =
        for {name, answer} <- answers,
            {:error, errors} <- [ExJsonSchema.Validator.validate(schema, answer)],
            do: {name, errors}

      assert invalid == []
    end

    # Sabotage: dropped "screen" from the screen state's required list in the
    # schema; the answer with no screen validated and this test went red.
    test "refuses a screen state that carries no screen" do
      schema = resolved_schema(@presented_schema)

      refute ExJsonSchema.Validator.valid?(schema, Map.delete(screen_answer(), "screen"))
    end

    # Sabotage: dropped "moves" from the screen state's required list in the
    # schema; the answer with no moves validated and this test went red.
    test "refuses a screen state that carries no moves" do
      schema = resolved_schema(@presented_schema)

      assert ExJsonSchema.Validator.valid?(schema, screen_answer())
      refute ExJsonSchema.Validator.valid?(schema, Map.delete(screen_answer(), "moves"))
    end

    # Sabotage: removed the done state's refusal of "screen"; the done answer
    # carrying a screen validated and this test went red.
    test "holds a key that belongs to one state to that state" do
      schema = resolved_schema(@presented_schema)
      screen = screen_answer()["screen"]

      assert ExJsonSchema.Validator.valid?(schema, %{
               "state" => "waiting",
               "reason" => "card_number_pending",
               "retry_after_ms" => 5000
             })

      assert ExJsonSchema.Validator.valid?(schema, %{
               "state" => "done",
               "result" => %{"card_issued" => true}
             })

      refute ExJsonSchema.Validator.valid?(schema, %{"state" => "done", "screen" => screen})
      refute ExJsonSchema.Validator.valid?(schema, %{"state" => "waiting", "result" => %{}})

      refute ExJsonSchema.Validator.valid?(
               schema,
               Map.put(screen_answer(), "reason", "card_number_pending")
             )

      refute ExJsonSchema.Validator.valid?(schema, %{"state" => "waiting", "retry_after_ms" => -1})

      refute ExJsonSchema.Validator.valid?(schema, %{"state" => "paused"})
    end

    # Sabotage: dropped "uniqueItems" from the moves outcomes; the repeated
    # outcome validated and this test went red.
    test "types the moves, each outcome listed once" do
      schema = resolved_schema(@presented_schema)
      moves = %{"outcomes" => ["details_submitted"], "back" => false}

      assert ExJsonSchema.Validator.valid?(schema, Map.put(screen_answer(), "moves", moves))

      refute ExJsonSchema.Validator.valid?(
               schema,
               Map.put(screen_answer(), "moves", %{
                 moves
                 | "outcomes" => ["details_submitted", "details_submitted"]
               })
             )

      refute ExJsonSchema.Validator.valid?(
               schema,
               Map.put(screen_answer(), "moves", Map.delete(moves, "back"))
             )
    end

    # Sabotage: dropped "minimum" from the progress step in the schema; the
    # step of zero validated and this test went red. And again with "of"
    # dropped from the progress's required list; the progress with no of
    # validated.
    test "admits an optional progress on a screen state, its step and of integers of at least 1" do
      schema = resolved_schema(@presented_schema)
      progress = %{"step" => 1, "of" => 3}

      assert ExJsonSchema.Validator.valid?(schema, screen_answer())
      assert ExJsonSchema.Validator.valid?(schema, Map.put(screen_answer(), "progress", progress))

      for malformed <- [
            %{"step" => 0, "of" => 3},
            %{"step" => 1, "of" => 0},
            %{"step" => 1.5, "of" => 3},
            %{"step" => 1},
            %{"of" => 3},
            "1 of 3"
          ] do
        refute ExJsonSchema.Validator.valid?(
                 schema,
                 Map.put(screen_answer(), "progress", malformed)
               ),
               "progress #{inspect(malformed)} validated"
      end
    end

    # Sabotage: dropped "pattern" from the hash definition in the schema; the
    # uppercase hash validated and this test went red. And again with the
    # hash dropped from the waiting state's forbidden keys; the waiting
    # answer carrying a hash validated.
    test "admits an optional hash on a screen state, 64 lowercase hexadecimal digits, and on no other state" do
      schema = resolved_schema(@presented_schema)
      hash = String.duplicate("0123456789abcdef", 4)

      refute Map.has_key?(screen_answer(), "hash")
      assert ExJsonSchema.Validator.valid?(schema, screen_answer())
      assert ExJsonSchema.Validator.valid?(schema, Map.put(screen_answer(), "hash", hash))

      for malformed <- [String.upcase(hash), String.slice(hash, 1..-1//1), hash <> "0", 64, nil] do
        refute ExJsonSchema.Validator.valid?(schema, Map.put(screen_answer(), "hash", malformed)),
               "hash #{inspect(malformed)} validated"
      end

      refute ExJsonSchema.Validator.valid?(schema, %{"state" => "waiting", "hash" => hash})
      refute ExJsonSchema.Validator.valid?(schema, %{"state" => "done", "hash" => hash})
    end

    # Sabotage: dropped "outcome" from the button's required list in the
    # schema; the button with no outcome validated and this test went red. And
    # again with "text", the boolean question's "label" and the choice
    # question's "answer_options" each dropped from its type's required list.
    test "holds an element of an enumerated type to its fields, and lets an element of another type through" do
      schema = resolved_schema(@presented_schema)

      button = %{
        "type" => "button",
        "key" => "details_next",
        "label" => "Continue",
        "outcome" => "details_submitted"
      }

      assert ExJsonSchema.Validator.valid?(schema, with_elements([button]))
      refute ExJsonSchema.Validator.valid?(schema, with_elements([Map.delete(button, "outcome")]))

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([Map.put(button, "condition", "context.returning == 'yes'")])
             )

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([
                 %{
                   "type" => "heading",
                   "key" => "details_heading",
                   "level" => 9,
                   "text" => "Get your library card"
                 }
               ])
             )

      assert ExJsonSchema.Validator.valid?(
               schema,
               with_elements([
                 %{
                   "type" => "text_question",
                   "key" => "first_name",
                   "label" => "First name",
                   "value" => "Ada"
                 }
               ])
             )

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([%{"type" => "text", "key" => "details_greeting"}])
             )

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([%{"type" => "boolean_question", "key" => "reminders_wanted"}])
             )

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([
                 %{
                   "type" => "choice_question",
                   "key" => "card_type",
                   "label" => "Which card?",
                   "select" => "one"
                 }
               ])
             )

      assert ExJsonSchema.Validator.valid?(
               schema,
               with_elements([
                 %{"type" => "card_preview", "key" => "card_preview", "theme" => "dark"}
               ])
             )
    end

    # A response the root holds is presented as written whatever its shape, so
    # the schema admits a value of any shape on each question type but the
    # secret question, and keeps it optional.
    #
    # Sabotage: typed the text question's value as a string in the schema; the
    # text question presenting a number its root held failed validation and
    # this test went red.
    test "admits a value of any shape, or none, on every question type but the secret question" do
      schema = resolved_schema(@presented_schema)

      questions = [
        %{"type" => "text_question", "key" => "seats", "label" => "How many seats?"},
        %{
          "type" => "choice_question",
          "key" => "plan",
          "label" => "Which plan?",
          "select" => "one",
          "answer_options" => [%{"value" => "personal", "label" => "Personal"}]
        },
        %{"type" => "boolean_question", "key" => "newsletter", "label" => "Send me news"}
      ]

      for question <- questions, value <- [:none, "personal", ["personal"], true, 2, nil] do
        node = if value == :none, do: question, else: Map.put(question, "value", value)

        assert ExJsonSchema.Validator.valid?(schema, with_elements([node])),
               "#{question["type"]} with #{inspect(value)}"
      end
    end

    # A help is rendered at resolve, so what a question presents is the text a
    # template rendered to: a string on every question type, and optional.
    #
    # Sabotage: dropped "help" from the text question's properties in the
    # schema; the text question presenting a number as its help validated and
    # this test went red. And again from the choice question's and from the
    # boolean question's.
    test "types a question's help as a string, and keeps it optional, on every question type" do
      schema = resolved_schema(@presented_schema)

      questions = [
        %{"type" => "text_question", "key" => "work_email", "label" => "Work email"},
        %{
          "type" => "choice_question",
          "key" => "plan",
          "label" => "Which plan?",
          "select" => "one",
          "answer_options" => [%{"value" => "personal", "label" => "Personal"}]
        },
        %{"type" => "boolean_question", "key" => "newsletter", "label" => "Send me news"},
        %{
          "type" => "secret_question",
          "key" => "account_pin",
          "label" => "Choose a PIN",
          "held" => false
        }
      ]

      for question <- questions do
        assert ExJsonSchema.Validator.valid?(schema, with_elements([question])), question["type"]

        assert ExJsonSchema.Validator.valid?(
                 schema,
                 with_elements([Map.put(question, "help", "Billed to Acme.")])
               ),
               question["type"]

        refute ExJsonSchema.Validator.valid?(
                 schema,
                 with_elements([Map.put(question, "help", 3)])
               ),
               question["type"]
      end
    end

    # A question's messages are carried as the document wrote them: an object
    # whose every value is a string, optional on every question type.
    #
    # Sabotage: dropped "messages" from the text question's properties in the
    # schema; the text question presenting a number as a message validated
    # and this test went red. And again from each of the other three types.
    test "types a question's messages as an object of strings, and keeps it optional, on every question type" do
      schema = resolved_schema(@presented_schema)

      questions = [
        %{"type" => "text_question", "key" => "work_email", "label" => "Work email"},
        %{
          "type" => "choice_question",
          "key" => "plan",
          "label" => "Which plan?",
          "select" => "one",
          "answer_options" => [%{"value" => "personal", "label" => "Personal"}]
        },
        %{"type" => "boolean_question", "key" => "newsletter", "label" => "Send me news"},
        %{
          "type" => "secret_question",
          "key" => "account_pin",
          "label" => "Choose a PIN",
          "held" => false
        }
      ]

      for question <- questions do
        keyed = Map.put(question, "messages", %{"response.required" => "Answer this one."})
        numeric = Map.put(question, "messages", %{"response.required" => 3})
        listed = Map.put(question, "messages", ["Answer this one."])

        assert ExJsonSchema.Validator.valid?(schema, with_elements([question])), question["type"]
        assert ExJsonSchema.Validator.valid?(schema, with_elements([keyed])), question["type"]
        refute ExJsonSchema.Validator.valid?(schema, with_elements([numeric])), question["type"]
        refute ExJsonSchema.Validator.valid?(schema, with_elements([listed])), question["type"]
      end
    end

    # Sabotage: removed the secret question's refusal of "value" from the
    # schema; the secret question carrying a value validated and this test
    # went red. And again with "held" dropped from its required list.
    test "holds a secret question to held and refuses a value on it" do
      schema = resolved_schema(@presented_schema)

      secret = %{
        "type" => "secret_question",
        "key" => "library_pin",
        "label" => "Choose a PIN for your library card",
        "required" => true,
        "held" => true
      }

      assert ExJsonSchema.Validator.valid?(schema, with_elements([secret]))
      refute ExJsonSchema.Validator.valid?(schema, with_elements([Map.put(secret, "value", "")]))
      refute ExJsonSchema.Validator.valid?(schema, with_elements([Map.delete(secret, "held")]))
      refute ExJsonSchema.Validator.valid?(schema, with_elements([%{secret | "held" => "yes"}]))
    end

    # Sabotage: removed the choice question's refusal of "answer_options_from"
    # from the schema; the element still carrying the path validated and this
    # test went red.
    test "holds a choice question to its options, possibly none, and refuses a path to them" do
      schema = resolved_schema(@presented_schema)

      plan = %{
        "type" => "choice_question",
        "key" => "plan",
        "label" => "Which plan?",
        "select" => "one",
        "answer_options" => []
      }

      assert ExJsonSchema.Validator.valid?(schema, with_elements([plan]))

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([Map.put(plan, "answer_options_from", "context.account.plans")])
             )

      refute ExJsonSchema.Validator.valid?(
               schema,
               with_elements([Map.delete(plan, "answer_options")])
             )
    end
  end

  describe "the submit schema" do
    # Both directions, as for the screen document schema: a case the decoder
    # accepts is a submit the schema validates, and a case it refuses is a
    # value the schema refuses. Both sides are asserted to occur, so a corpus
    # that lost every refusal could not pass this vacuously.
    #
    # Sabotage: dropped "responses" from the schema's required list; the case
    # whose submit carries no responses validated while the decoder refuses
    # it, and this test went red.
    test "validates exactly the submits the decoding corpus accepts" do
      schema = resolved_schema(@submit_schema)
      decoded = cases("corpus/journey/decode_submit.json")

      assert decoded |> Enum.map(& &1["expected"]["ok"]) |> Enum.uniq() |> Enum.sort() ==
               [false, true]

      disagreements =
        for %{"name" => name, "input" => input, "expected" => expected} <- decoded,
            valid <- [ExJsonSchema.Validator.valid?(schema, input["submit"])],
            valid != expected["ok"],
            do: {name, valid, expected["ok"]}

      assert disagreements == []
    end

    # Sabotage: typed "outcome" as ["string", "null"] in the schema; the submit
    # with a null outcome validated and this test went red.
    test "refuses each key missing or of the wrong type, and lets a further key through" do
      schema = resolved_schema(@submit_schema)
      submit = %{"screen" => "account", "outcome" => "account_created", "responses" => %{}}

      assert ExJsonSchema.Validator.valid?(schema, submit)
      assert ExJsonSchema.Validator.valid?(schema, Map.put(submit, "variant", "b"))

      for key <- ["screen", "outcome", "responses"] do
        refute ExJsonSchema.Validator.valid?(schema, Map.delete(submit, key)), key
        refute ExJsonSchema.Validator.valid?(schema, Map.put(submit, key, nil)), key
      end

      refute ExJsonSchema.Validator.valid?(schema, %{submit | "responses" => []})
    end

    # Sabotage: dropped the back request's "not" of a required outcome; the
    # back true beside a null outcome validated while the decoder refuses it,
    # and this test went red.
    test "validates a back request of screen and back true, and nothing near it" do
      schema = resolved_schema(@submit_schema)
      back = %{"screen" => "plan", "back" => true}

      assert ExJsonSchema.Validator.valid?(schema, back)
      assert ExJsonSchema.Validator.valid?(schema, Map.put(back, "responses", %{"plan" => "x"}))
      refute ExJsonSchema.Validator.valid?(schema, Map.delete(back, "screen"))
      refute ExJsonSchema.Validator.valid?(schema, %{back | "screen" => 2})
      refute ExJsonSchema.Validator.valid?(schema, Map.put(back, "outcome", nil))

      for value <- [false, "true", 1, nil] do
        refute ExJsonSchema.Validator.valid?(schema, %{back | "back" => value}), inspect(value)
      end

      assert ExJsonSchema.Validator.valid?(
               schema,
               Map.merge(back, %{"outcome" => "plan_chosen", "responses" => %{}})
             )
    end
  end

  describe "the finding schema" do
    # The findings are the package's own, put through the one encoder as a
    # host puts them on the wire: submit findings with and without a field, a
    # response finding, a document finding and a template finding with a
    # position, so field, element_key and position are each exercised with a
    # value and with null.
    #
    # Sabotage: typed "element_key" as a string only in the schema; every finding
    # whose element_key is nil failed validation and this test went red. And
    # again with "field" typed so; the not-an-object finding failed and it
    # went red.
    test "validates the data form of findings the package raises" do
      schema = resolved_schema(@finding_schema)
      findings = Enum.map(raised_findings(), &Riddler.Encoding.to_data/1)

      for key <- ["field", "element_key", "position", "author_message"] do
        assert Enum.any?(findings, &is_nil(&1[key])), key
        assert Enum.any?(findings, &(not is_nil(&1[key]))), key
      end

      invalid =
        for finding <- findings,
            {:error, errors} <- [ExJsonSchema.Validator.validate(schema, finding)],
            do: {finding, errors}

      assert invalid == []
    end

    # Sabotage: dropped "position" from the schema's required list; the
    # finding without it validated and this test went red. And again with the
    # type removed from "message"; the numeric message validated and it went
    # red. And again with "author_message" dropped from the required list, and
    # with its type widened to any value; each went red.
    test "holds every key present and typed, and lets a further key through" do
      schema = resolved_schema(@finding_schema)

      finding = %{
        "code" => "submit.missing_field",
        "message" => ~s(the submit carries no "outcome"),
        "field" => "outcome",
        "element_key" => nil,
        "position" => nil,
        "author_message" => nil
      }

      assert ExJsonSchema.Validator.valid?(schema, finding)
      assert ExJsonSchema.Validator.valid?(schema, Map.put(finding, "hint", "later"))

      for key <- ["code", "message", "field", "element_key", "position", "author_message"] do
        refute ExJsonSchema.Validator.valid?(schema, Map.delete(finding, key)), key
      end

      refute ExJsonSchema.Validator.valid?(schema, %{finding | "code" => nil})
      refute ExJsonSchema.Validator.valid?(schema, %{finding | "message" => 1})
      refute ExJsonSchema.Validator.valid?(schema, %{finding | "field" => 1})
      refute ExJsonSchema.Validator.valid?(schema, %{finding | "element_key" => 1})
      refute ExJsonSchema.Validator.valid?(schema, %{finding | "author_message" => 1})
      assert ExJsonSchema.Validator.valid?(schema, %{finding | "author_message" => "Try again."})
      assert ExJsonSchema.Validator.valid?(schema, %{finding | "field" => nil})

      for position <- [
            %{"line" => 0, "column" => 1},
            %{"line" => 1, "column" => 0},
            %{"line" => 1},
            %{"line" => 1.5, "column" => 1},
            [1, 1]
          ] do
        refute ExJsonSchema.Validator.valid?(schema, %{finding | "position" => position}),
               inspect(position)
      end

      assert ExJsonSchema.Validator.valid?(schema, %{
               finding
               | "position" => %{"line" => 1, "column" => 3}
             })
    end
  end

  defp raised_findings do
    {:error, submit} = Riddler.Journey.decode_submit(%{"screen" => 2})
    {:error, not_an_object} = Riddler.Journey.decode_submit("account")
    {:error, template} = Riddler.Template.compile("{% include 'x' %}")

    document =
      Document.admit(%{
        "schema_version" => 1,
        "id" => "edoc_signup_screens",
        "screens" => [
          %{
            "key" => "account",
            "title" => "Create your account",
            "nodes" => [
              %{
                "type" => "text_question",
                "key" => "email",
                "label" => "Email",
                "required" => true
              },
              %{
                "type" => "boolean_question",
                "key" => "terms",
                "label" => "I accept the terms",
                "required" => true,
                "messages" => %{"response.required" => "Accept the terms to continue."}
              },
              %{"type" => "heading", "key" => "account_heading"}
            ]
          }
        ]
      })

    {:error, response} =
      Riddler.Screens.validate_screen(document, "account", %{"responses" => %{}})

    {:error, admit} = Document.validate(document)

    submit ++ not_an_object ++ template ++ response ++ admit
  end

  # The first screen answer the journey presentation corpus states.
  defp screen_answer do
    "corpus/journey/present.json"
    |> cases()
    |> Enum.map(& &1["expected"])
    |> Enum.find(&(&1["state"] == "screen"))
  end

  defp with_elements(elements), do: put_in(screen_answer(), ["screen", "elements"], elements)

  defp named_set?(%{"input" => %{"opts" => %{"supports" => [_ | _]}}}), do: true
  defp named_set?(_case), do: false

  # -- running one case -------------------------------------------------------

  # The runner, the one encoder and the canonical form all live in
  # `Riddler.Corpus` rather than here, because `mix riddler.corpus` emits this
  # corpus into a second repository and has to run every case before it copies
  # it out. Two copies of that logic would let the emitted corpus describe a
  # runtime this suite never ran.

  defp mismatches(path), do: Riddler.Corpus.mismatches(path)

  # A case file shaped like a real one and naming the capability this version
  # retired. It is written to a temporary path rather than into `corpus/`,
  # because the corpus is what the file lists above hold to the tree and a file
  # there naming a capability the runner does not carry is exactly what those
  # lists exist to refuse.
  defp retired_capability_case do
    %{
      "capability" => "screens.validate_responses",
      "cases" => [
        %{
          "name" => "a case naming the capability this version retired",
          "input" => %{
            "document" => %{
              "id" => "edoc_signup_screens",
              "schema_version" => 1,
              "screens" => [
                %{"key" => "account", "title" => "Create your account", "nodes" => []}
              ]
            },
            "responses" => %{},
            "screen" => "account"
          },
          "expected" => %{"ok" => true}
        }
      ]
    }
  end

  # -- the documents the corpus carries ---------------------------------------

  defp every_document do
    admitted_documents() ++ carried_documents() ++ resolved_documents()
  end

  defp admitted_documents do
    for one <- cases("corpus/screens/admit.json"),
        one["expected"]["admitted"],
        do: {one["name"], one["input"]["document"]}
  end

  defp carried_documents do
    for path <- [
          "corpus/screens/resolve.json",
          "corpus/screens/validate_screen.json",
          "corpus/journey/present.json"
        ],
        one <- cases(path),
        do: {one["name"], one["input"]["document"]}
  end

  defp resolved_documents do
    for one <- cases("corpus/screens/resolve.json"),
        is_nil(one["input"]["screen"]),
        do: {one["name"] <> " (resolved)", one["expected"]}
  end

  # -- reading and canonical form ---------------------------------------------

  defp read(path), do: Riddler.Corpus.read(path)

  defp cases(path), do: Riddler.Corpus.cases(path)

  defp canonical(value), do: Riddler.Corpus.canonical(value)

  defp repeated_names(path) do
    names = Enum.map(cases(path), & &1["name"])
    Enum.uniq(names -- Enum.uniq(names))
  end

  defp resolved_schema(path), do: path |> read() |> ExJsonSchema.Schema.resolve()

  # -- the retired spellings --------------------------------------------------

  # Every hit of a retired spelling in a JSON tree, as `{at, string, word}`,
  # where `at` is the dotted path the string sits at so that a reader can find
  # it.
  #
  # Matching is by WORD, not by substring: each string is cut into words on
  # everything that is not a letter or a digit, on every lower-to-upper
  # transition, and before a capital that starts a word after a run of
  # capitals, and each word is compared whole, singular or plural. So
  # `on_action`, `onAction`, `UIAction`, `actions` and "Action taken" are hits,
  # while `transaction`, `answer_options` and the schema's own
  # `additionalProperties` are not. A regular expression is the obvious way to say "whole word" and the
  # wrong one here, because `\b` counts `_` as a word character:
  # `~r/\baction\b/` matches "Action taken" but misses `on_action`, which is the
  # compound a document is likeliest to carry.
  #
  # `file` is the file the value was read from, and it is what lets an entry in
  # `@spelling_exemptions` name one string rather than a class of them; the
  # exemptions are passed rather than read so that the tests can drive the check
  # with an entry without one having to exist.
  defp retired_spellings_in(value, file \\ nil, exemptions \\ @spelling_exemptions) do
    for {at, string} <- strings(value, []),
        not exempt?(exemptions, file, at),
        word <- words(string),
        spelling = retired_spelling(word),
        do: {at, string, spelling}
  end

  defp exempt?(exemptions, file, at) do
    Enum.any?(exemptions, fn {exempt_file, exempt_path, _reason} ->
      exempt_file == file and exempt_path == at
    end)
  end

  # The spelling a word carries, or `nil`. A plural names what its singular
  # names, so `actions` is reported as `action`: the fix is the word, not the
  # inflection. `answers` is itself retired and its singular `answer` is not, so
  # cutting one trailing `s` never reaches past the three spellings. A trailing
  # `es` is not cut: none of the three forms its plural with it.
  defp retired_spelling(word) do
    cond do
      word in @retired_spellings ->
        word

      String.replace_suffix(word, "s", "") in @retired_spellings ->
        String.replace_suffix(word, "s", "")

      true ->
        nil
    end
  end

  defp strings(map, path) when is_map(map) do
    Enum.flat_map(map, fn {key, value} ->
      at = path ++ [key]
      [{location(at), key} | strings(value, at)]
    end)
  end

  defp strings(list, path) when is_list(list) do
    list
    |> Enum.with_index()
    |> Enum.flat_map(fn {value, index} -> strings(value, path ++ [index]) end)
  end

  defp strings(value, path) when is_binary(value), do: [{location(path), value}]
  defp strings(_value, _path), do: []

  defp location(path), do: Enum.join(path, ".")

  # The case-boundary splits run before the downcase, because downcasing is what
  # destroys the boundary. The first cuts a lower-to-upper transition
  # (`onAction`); the second cuts before a capital that starts a word after a
  # run of capitals (`UIAction`), and leaves a run with no lower after it whole.
  defp words(string) do
    string
    |> String.replace(~r/(?<=[a-z0-9])(?=[A-Z])/, " ")
    |> String.replace(~r/(?<=[A-Z])(?=[A-Z][a-z])/, " ")
    |> String.downcase()
    |> String.split(~r/[^a-z0-9]+/, trim: true)
  end
end
