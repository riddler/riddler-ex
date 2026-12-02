defmodule Riddler.JourneyTest do
  use ExUnit.Case, async: true

  doctest Riddler.Journey

  alias Riddler.Journey
  alias Riddler.Screens.Document

  # Patron registration: a details screen whose greeting reads a response,
  # and a pickup screen whose hint reads the host's context and whose button
  # writes.
  @document %{
    "schema_version" => 1,
    "id" => "patron_registration",
    "screens" => [
      %{
        "key" => "patron_details",
        "title" => "Get your library card",
        "nodes" => [
          %{
            "type" => "text",
            "key" => "details_greeting",
            "condition" => "responses.first_name != ''",
            "text" => "Nice to meet you, {{ responses.first_name }}."
          },
          %{
            "type" => "text_question",
            "key" => "first_name",
            "label" => "First name",
            "required" => true
          }
        ]
      },
      %{
        "key" => "card_pickup",
        "title" => "Pick up your card",
        "nodes" => [
          %{
            "type" => "text",
            "key" => "pickup_hint",
            "text" => "Collect your card at {{ context.branch_name }}."
          },
          %{
            "type" => "button",
            "key" => "card_adult",
            "label" => "Adult card",
            "outcome" => "card_chosen",
            "writes" => %{"responses.card_type" => ["const", "adult"]}
          }
        ]
      }
    ]
  }

  setup do
    %{document: Document.admit(@document)}
  end

  describe "present/3 for a screen" do
    # Sabotage: answered the screen without putting it through the encoder,
    # so its keys stayed atoms; the string-keyed match failed and this test
    # went red.
    test "answers the resolved screen in data form, every key a string", %{document: document} do
      root = %{"responses" => %{"first_name" => "Ada"}}

      assert {:ok,
              %{
                "state" => "screen",
                "screen" => %{
                  "key" => "patron_details",
                  "title" => "Get your library card",
                  "elements" => [
                    %{
                      "type" => "text",
                      "key" => "details_greeting",
                      "text" => "Nice to meet you, Ada."
                    },
                    %{
                      "type" => "text_question",
                      "key" => "first_name",
                      "label" => "First name",
                      "required" => true
                    }
                  ],
                  "diagnostics" => %{"missing_variables" => [], "undecidable_conditions" => []}
                }
              }} = Journey.present(document, {:screen, "patron_details"}, root)
    end

    # Sabotage: answered the screen without its diagnostics, as the corpus
    # runner's single-screen path for resolution does; the answer carried no
    # "diagnostics" key and this test went red.
    test "carries the diagnostics of resolving that screen inside it", %{document: document} do
      assert {:ok, %{"screen" => screen}} =
               Journey.present(document, {:screen, "patron_details"}, %{})

      assert screen["elements"] |> Enum.map(& &1["key"]) == ["first_name"]

      assert screen["diagnostics"] == %{
               "missing_variables" => [],
               "undecidable_conditions" => [
                 %{"key" => "details_greeting", "condition" => "responses.first_name != ''"}
               ]
             }

      assert {:ok, %{"screen" => screen}} =
               Journey.present(document, {:screen, "card_pickup"}, %{})

      assert screen["diagnostics"]["missing_variables"] == [
               %{"key" => "pickup_hint", "variable" => "context.branch_name"}
             ]
    end

    # Sabotage: dropped the writes from the encoded element; the button came back
    # without them and this test went red.
    test "carries a button's writes through untouched", %{document: document} do
      root = %{"context" => %{"branch_name" => "Central"}}

      assert {:ok, %{"screen" => %{"elements" => [hint, button]}}} =
               Journey.present(document, {:screen, "card_pickup"}, root)

      assert hint["text"] == "Collect your card at Central."
      assert button["writes"] == %{"responses.card_type" => ["const", "adult"]}
      refute Map.has_key?(button, "condition")
    end

    # Sabotage: answered an undeclared key with a screen state and an empty
    # screen; the error was not returned and this test went red.
    test "refuses a key the document does not declare", %{document: document} do
      assert Journey.present(document, {:screen, "card_renewal"}, %{}) ==
               {:error, :no_such_screen}

      assert Journey.present(document, {:screen, nil}, %{}) == {:error, :no_such_screen}
    end

    # Sabotage: folded the root's other keys into its context before
    # resolving; the third root key reached the template and this test went
    # red.
    test "reads the root for context and responses and nothing else", %{document: document} do
      root = %{"context" => %{}, "branch_name" => "Central"}

      assert {:ok, %{"screen" => %{"elements" => [hint, _button]}}} =
               Journey.present(document, {:screen, "card_pickup"}, root)

      assert hint["text"] == "Collect your card at ."
    end
  end

  describe "present/3 and a screen's moves" do
    # Patron registration's pickup screen: a container offering one of two
    # cards, a button only some visitors see, and one every visitor sees.
    @pickup %{
      "schema_version" => 1,
      "id" => "patron_registration",
      "screens" => [
        %{
          "key" => "card_pickup",
          "title" => "Pick up your card",
          "nodes" => [
            %{
              "type" => "variant",
              "key" => "card_offer",
              "nodes" => [
                %{
                  "type" => "button",
                  "key" => "card_adult",
                  "label" => "Adult card",
                  "condition" => "context.age >= 18",
                  "outcome" => "adult_card_chosen"
                },
                %{
                  "type" => "button",
                  "key" => "card_junior",
                  "label" => "Junior card",
                  "outcome" => "junior_card_chosen"
                }
              ]
            },
            %{
              "type" => "button",
              "key" => "pickup_later",
              "label" => "Pick it up later",
              "condition" => "context.desk_open == false",
              "outcome" => "pickup_deferred"
            },
            %{
              "type" => "button",
              "key" => "pickup_confirm",
              "label" => "I will pick it up now",
              "outcome" => "pickup_confirmed"
            }
          ]
        }
      ]
    }

    defp moves(document, status, root) do
      {:ok, %{"moves" => moves}} = Journey.present(document, status, root)
      moves
    end

    # Sabotage: read the outcomes off the document's screen rather than the
    # resolved one; the hidden button and the losing candidate were listed and
    # this test went red.
    test "lists the outcome of each shown button in document order, and no other" do
      document = Document.admit(@pickup)
      status = {:screen, "card_pickup"}

      assert moves(document, status, %{"context" => %{"age" => 30, "desk_open" => true}}) ==
               %{"outcomes" => ["adult_card_chosen", "pickup_confirmed"], "back" => false}

      assert moves(document, status, %{"context" => %{"age" => 12, "desk_open" => false}}) ==
               %{
                 "outcomes" => ["junior_card_chosen", "pickup_deferred", "pickup_confirmed"],
                 "back" => false
               }
    end

    # Sabotage: answered the moves inside the screen rather than beside it;
    # the answer's "moves" key was absent and this test went red.
    test "sits beside the screen, and a screen with no button lists no outcomes",
         %{document: document} do
      assert {:ok, %{"screen" => screen, "moves" => moves}} =
               Journey.present(document, {:screen, "patron_details"}, %{})

      refute Map.has_key?(screen, "moves")
      assert moves == %{"outcomes" => [], "back" => false}
    end

    # Sabotage: answered back false whatever the opts carried; the back true
    # opts answered false and this test went red.
    test "answers back from the screen opts, false where they carry none",
         %{document: document} do
      status = fn opts -> {:screen, "card_pickup", opts} end

      assert moves(document, status.(%{"back" => true}), %{})["back"] == true
      assert moves(document, status.(%{"back" => false}), %{})["back"] == false

      assert Journey.present(document, status.(%{}), %{}) ==
               Journey.present(document, {:screen, "card_pickup"}, %{})

      assert Journey.present(document, status.(%{"trail" => ["patron_details"]}), %{}) ==
               Journey.present(document, {:screen, "card_pickup"}, %{})
    end

    # Sabotage: answered a "back" of any type as given rather than refusing
    # one that is not a boolean; the string back was answered as a screen and
    # this test went red.
    test "refuses opts that are not a map or carry a back that is not a boolean",
         %{document: document} do
      for opts <- [%{"back" => "yes"}, %{"back" => nil}, true, nil, ["back"], URI.parse("/")] do
        assert Journey.present(document, {:screen, "card_pickup", opts}, %{}) ==
                 {:error, :unknown_status},
               "opts #{inspect(opts)} was not refused"
      end

      assert Journey.present(document, {:screen, "card_renewal", %{"back" => true}}, %{}) ==
               {:error, :no_such_screen}
    end

    # Sabotage: dropped `uniq: true` from outcomes/1; the outcome two shown
    # buttons of an unvalidated document raise was listed twice and this test
    # went red.
    test "lists an outcome once for a document validate/1 refuses" do
      raw =
        update_in(@pickup, ["screens", Access.at(0), "nodes"], fn nodes ->
          nodes ++
            [
              %{
                "type" => "button",
                "key" => "pickup_confirm_again",
                "label" => "Yes, now",
                "outcome" => "pickup_confirmed"
              },
              %{"type" => "button", "key" => "pickup_numbered", "label" => "Now", "outcome" => 5}
            ]
        end)

      document = Document.admit(raw)
      assert {:error, _findings} = Document.validate(document)

      assert moves(document, {:screen, "card_pickup"}, %{"context" => %{"age" => 30}}) ==
               %{"outcomes" => ["adult_card_chosen", "pickup_confirmed"], "back" => false}
    end
  end

  describe "present/3 and a screen's progress" do
    # A merchant signup wizard's details screen, the first of the host's
    # three steps.
    @signup %{
      "schema_version" => 1,
      "id" => "merchant_signup",
      "screens" => [
        %{
          "key" => "business_details",
          "title" => "Tell us about your business",
          "nodes" => [
            %{
              "type" => "text_question",
              "key" => "business_name",
              "label" => "Business name",
              "required" => true
            },
            %{
              "type" => "button",
              "key" => "business_next",
              "label" => "Continue",
              "outcome" => "business_submitted"
            }
          ]
        }
      ]
    }

    defp signup_status(opts), do: {:screen, "business_details", opts}

    # Sabotage: carried the host's progress map whole rather than its step and
    # of alone; the "label" beside them reached the answer and this test went
    # red.
    test "answers the progress the host supplied beside the moves, its step and of alone" do
      document = Document.admit(@signup)
      opts = %{"progress" => %{"step" => 1, "of" => 3, "label" => "Getting started"}}

      assert {:ok, answer} = Journey.present(document, signup_status(opts), %{})
      assert answer["progress"] == %{"step" => 1, "of" => 3}
      assert Map.keys(answer) |> Enum.sort() == ["moves", "progress", "screen", "state"]

      assert {:ok, %{"progress" => %{"step" => 1, "of" => 1}}} =
               Journey.present(
                 document,
                 signup_status(%{"progress" => %{"step" => 1, "of" => 1}}),
                 %{}
               )

      assert {:ok, %{"progress" => %{"step" => 3, "of" => 3}}} =
               Journey.present(
                 document,
                 signup_status(%{"progress" => %{"step" => 3, "of" => 3}}),
                 %{}
               )
    end

    # Sabotage: put a progress of step 1 of 1 on every screen answer the host
    # passed none for; each answer carried a "progress" key and this test went
    # red.
    test "answers no progress where the host supplied none, exactly as before" do
      document = Document.admit(@signup)
      bare = Journey.present(document, {:screen, "business_details"}, %{})

      assert {:ok, answer} = bare
      refute Map.has_key?(answer, "progress")

      for opts <- [%{}, %{"back" => false}, %{"trail" => ["business_details"]}] do
        assert Journey.present(document, signup_status(opts), %{}) == bare
      end

      assert {:ok, with_back} = Journey.present(document, signup_status(%{"back" => true}), %{})
      refute Map.has_key?(with_back, "progress")
    end

    # Back and progress leave each other untouched: the answer with progress
    # is the answer without it, plus the progress key, for either back.
    #
    # Sabotage: dropped the progress from every answer whatever the host
    # supplied; the answer with progress equalled the one without and this
    # test went red.
    test "changes nothing of the answer but the progress key" do
      document = Document.admit(@signup)
      progress = %{"step" => 2, "of" => 3}

      for back <- [true, false] do
        {:ok, without} = Journey.present(document, signup_status(%{"back" => back}), %{})

        {:ok, with} =
          Journey.present(
            document,
            signup_status(%{"back" => back, "progress" => progress}),
            %{}
          )

        assert with == Map.put(without, "progress", progress)
      end
    end

    # Sabotage: accepted a step above of; the step 4 of 3 was answered as a
    # screen and this test went red. And again with the step's floor moved
    # from 1 to 0; the step 0 of 3 was answered as a screen.
    test "refuses a progress that is not a map of step and of, each at least 1, step not above of" do
      document = Document.admit(@signup)
      a_struct = URI.parse("/") |> Map.put("step", 1) |> Map.put("of", 3)

      malformed = [
        "1 of 3",
        nil,
        [1, 3],
        a_struct,
        %{"of" => 3},
        %{"step" => 1},
        %{"step" => 1.5, "of" => 3},
        %{"step" => "1", "of" => 3},
        %{"step" => 1, "of" => 3.5},
        %{"step" => 1, "of" => nil},
        %{"step" => 0, "of" => 3},
        %{"step" => -1, "of" => 3},
        %{"step" => 1, "of" => 0},
        %{"step" => 4, "of" => 3},
        %{step: 1, of: 3}
      ]

      for progress <- malformed do
        assert Journey.present(document, signup_status(%{"progress" => progress}), %{}) ==
                 {:error, :unknown_status},
               "progress #{inspect(progress)} was not refused"
      end
    end

    # Pins the order the moduledoc states: the opts are read before the key is
    # looked up, so malformed opts answer an unknown status whatever the key
    # names, and well-formed opts answer a missing screen for an undeclared
    # key.
    #
    # Sabotage: resolved the screen before reading the opts; the malformed
    # opts on an undeclared key answered :no_such_screen and this test went
    # red.
    test "refuses malformed opts as an unknown status before it looks the key up" do
      document = Document.admit(@signup)
      undeclared = fn opts -> {:screen, "business_review", opts} end

      for opts <- [%{"back" => "yes"}, true, %{"progress" => %{"step" => 4, "of" => 3}}] do
        assert Journey.present(document, undeclared.(opts), %{}) == {:error, :unknown_status},
               "opts #{inspect(opts)} on an undeclared key was not an unknown status"
      end

      assert Journey.present(
               document,
               undeclared.(%{"progress" => %{"step" => 1, "of" => 3}}),
               %{}
             ) == {:error, :no_such_screen}
    end
  end

  describe "present/3 and a screen's hash" do
    # A client of the signup wizard that names the first core set.
    @named %{"supports" => ["riddler.screens/1"]}

    # Sabotage: took the hash over the answer with a "presented_at" of
    # System.unique_integer/0 put on it; the second call's hash differed from
    # the first and this test went red. And again with the hash taken over
    # :erlang.term_to_binary/1 of the answer; it no longer matched the digest
    # of the canonical form and this test went red. And again with the hash
    # never put on, a set named or not; the answer to a client naming a set
    # carried none and this test went red.
    test "is the same on every call to a client naming a set, the SHA-256 of the answer's canonical form without it" do
      document = Document.admit(@signup)

      status =
        signup_status(
          Map.merge(@named, %{"back" => true, "progress" => %{"step" => 1, "of" => 3}})
        )

      root = %{"responses" => %{"business_name" => "Acme Card Services"}}

      assert {:ok, %{"hash" => hash} = answer} = Journey.present(document, status, root)
      assert hash =~ ~r/\A[0-9a-f]{64}\z/

      for _call <- 1..3 do
        assert Journey.present(document, status, root) == {:ok, answer}
      end

      canonical = answer |> Map.delete("hash") |> Riddler.Corpus.canonical()
      assert hash == :sha256 |> :crypto.hash(canonical) |> Base.encode16(case: :lower)
    end

    # Sabotage: took the hash over the answer's "state" and "moves" alone; the
    # answer whose shown question carried another value kept the same hash
    # and this test went red. And again with "progress" left out of what the
    # hash covers; the answers at step 1 and step 2 shared a hash.
    test "differs when a shown element, the moves or the progress differ" do
      document = Document.admit(@signup)

      hash = fn opts, root ->
        {:ok, answer} = Journey.present(document, signup_status(Map.merge(@named, opts)), root)
        Map.fetch!(answer, "hash")
      end

      bare = hash.(%{}, %{})

      assert hash.(%{}, %{"responses" => %{"business_name" => "Acme"}}) != bare
      assert hash.(%{"back" => true}, %{}) != bare

      assert hash.(%{"progress" => %{"step" => 1, "of" => 3}}, %{}) !=
               hash.(%{"progress" => %{"step" => 2, "of" => 3}}, %{})
    end

    # Sabotage: put the hash on every screen answer, a set named or not; the
    # answers to a client naming no set carried a "hash" and this test went
    # red.
    test "is not carried by a screen answer to a client naming no set, which is otherwise the same answer" do
      document = Document.admit(@signup)
      {:ok, named} = Journey.present(document, signup_status(@named), %{})

      for status <- [
            {:screen, "business_details"},
            signup_status(%{}),
            signup_status(%{"supports" => []}),
            signup_status(%{"back" => false})
          ] do
        assert {:ok, answer} = Journey.present(document, status, %{})
        refute Map.has_key?(answer, "hash"), inspect(status)
        assert answer == Map.delete(named, "hash")
      end
    end

    # Sabotage: put the hash on the refusal fit answers for an unsupported
    # element; the refusal carried a "hash" and this test went red.
    test "is carried by no waiting or done answer, the unsupported elements refusal included" do
      document = Document.admit(@signup)

      for status <- [
            :waiting,
            {:waiting, %{"reason" => "card_number_pending"}},
            :done,
            {:done, %{"plan" => "team"}},
            signup_status(%{"supports" => ["signup.kinds/1"]})
          ] do
        assert {:ok, answer} = Journey.present(document, status, %{})
        refute Map.has_key?(answer, "hash"), inspect(status)
      end
    end
  end

  describe "present/3 for waiting and done" do
    # Sabotage: made the waiting clause answer "done"; the state no longer
    # matched and this test went red.
    test "answers the state alone, with nothing beside it", %{document: document} do
      assert Journey.present(document, :waiting, %{}) == {:ok, %{"state" => "waiting"}}
      assert Journey.present(document, :done, %{}) == {:ok, %{"state" => "done"}}
    end

    # Sabotage: made the waiting clause answer {:error, :no_such_screen} for a
    # document declaring no screen; the empty document came back as an error
    # rather than the state and this test went red.
    test "does not read the document" do
      empty =
        Document.admit(%{
          "schema_version" => 1,
          "id" => "patron_registration_empty",
          "screens" => []
        })

      assert Journey.present(empty, :waiting, %{}) == {:ok, %{"state" => "waiting"}}
      assert Journey.present(empty, :done, %{}) == {:ok, %{"state" => "done"}}
    end
  end

  describe "present/3 for waiting with info" do
    # Sabotage: made the waiting info clause drop "retry_after_ms" from the
    # answer; the first answer came back with the reason alone and this test
    # went red.
    test "answers the reason and the retry hint beside the state, each only where supplied",
         %{document: document} do
      assert Journey.present(
               document,
               {:waiting, %{"reason" => "card_number_pending", "retry_after_ms" => 5000}},
               %{}
             ) ==
               {:ok,
                %{
                  "state" => "waiting",
                  "reason" => "card_number_pending",
                  "retry_after_ms" => 5000
                }}

      assert Journey.present(document, {:waiting, %{"reason" => "card_number_pending"}}, %{}) ==
               {:ok, %{"state" => "waiting", "reason" => "card_number_pending"}}

      assert Journey.present(document, {:waiting, %{"retry_after_ms" => 0}}, %{}) ==
               {:ok, %{"state" => "waiting", "retry_after_ms" => 0}}
    end

    # Sabotage: made the waiting info clause carry every key of the info onto
    # the answer; the unread key reached it and this test went red.
    test "answers an info carrying neither key exactly as the bare waiting status",
         %{document: document} do
      bare = Journey.present(document, :waiting, %{})

      assert Journey.present(document, {:waiting, %{}}, %{}) == bare
      assert Journey.present(document, {:waiting, %{"queue_position" => 3}}, %{}) == bare

      assert Journey.present(document, {:waiting, %{reason: "card_number_pending"}}, %{}) == bare
    end

    # Sabotage: made `retry_after_ms` accept any integer, below zero included;
    # the -1 hint came back as an answer and this test went red. And again
    # with the reason check accepting any value; the integer reason came back
    # as an answer and this test went red. And again with the map guard
    # dropping `not is_struct/1`; the struct came back as an answer and this
    # test went red.
    test "refuses an info that is not a map or carries a named key of the wrong type",
         %{document: document} do
      for info <- [
            "card_number_pending",
            nil,
            [{"reason", "card_number_pending"}],
            %{"reason" => 42},
            %{"reason" => nil},
            %{"reason" => :card_number_pending},
            %{"retry_after_ms" => -1},
            %{"retry_after_ms" => 1.5},
            %{"retry_after_ms" => "5000"},
            %{"reason" => "card_number_pending", "retry_after_ms" => -1},
            URI.parse("https://example.com")
          ] do
        assert Journey.present(document, {:waiting, info}, %{}) == {:error, :unknown_status},
               "expected #{inspect(info)} to be refused"
      end
    end

    # Sabotage: made the waiting info clause match only a document declaring
    # a screen; the document declaring none fell through to
    # {:error, :unknown_status} and this test went red.
    test "does not read the document" do
      empty =
        Document.admit(%{
          "schema_version" => 1,
          "id" => "patron_registration_empty",
          "screens" => []
        })

      assert Journey.present(empty, {:waiting, %{"reason" => "card_number_pending"}}, %{}) ==
               {:ok, %{"state" => "waiting", "reason" => "card_number_pending"}}
    end
  end

  describe "present/3 for done with a result" do
    # Sabotage: made the done result clause answer the done state alone; the
    # result was missing from the answer and this test went red.
    test "answers the result whole beside the state", %{document: document} do
      result = %{
        "card_number" => "EXAMPLE-CARD-0001",
        "pickup" => %{"branch_name" => "Central Library", "ready" => true},
        "reminders" => ["email", "post"],
        "guardian" => nil
      }

      assert Journey.present(document, {:done, result}, %{}) ==
               {:ok, %{"state" => "done", "result" => result}}
    end

    # Sabotage: made the done result clause carry the result as the host
    # passed it, without the data form; the atom key and the atom value came
    # back as atoms and this test went red. And again with the struct inside
    # left as a struct; it came back as a struct and this test went red. And
    # again with only the top level encoded; the nested atom and struct came
    # back as they were and this test went red.
    test "carries the result in the answer's data form", %{document: document} do
      result = %{
        "status" => :issued,
        "pickup_url" => URI.parse("https://example.com/pickup"),
        "pickup" => %{branch: :central, links: [URI.parse("https://example.com/hours")]},
        card_number: "EXAMPLE-CARD-0001"
      }

      assert {:ok, %{"state" => "done", "result" => carried}} =
               Journey.present(document, {:done, result}, %{})

      assert carried["card_number"] == "EXAMPLE-CARD-0001"
      assert carried["status"] == "issued"
      assert %{"host" => "example.com", "path" => "/pickup"} = carried["pickup_url"]
      refute is_struct(carried["pickup_url"])
      assert %{"branch" => "central", "links" => [link]} = carried["pickup"]
      assert %{"host" => "example.com", "path" => "/hours"} = link
      refute is_struct(link)
    end

    # Sabotage: made the done result clause drop an empty result to the bare
    # done answer; the "result" key was missing and this test went red.
    test "answers an empty result as an empty map, and the bare done form unchanged",
         %{document: document} do
      assert Journey.present(document, {:done, %{}}, %{}) ==
               {:ok, %{"state" => "done", "result" => %{}}}

      assert Journey.present(document, :done, %{}) == {:ok, %{"state" => "done"}}
    end

    # Sabotage: made the done result clause's guard accept any term; the
    # string result came back as an answer and this test went red. And again
    # with the guard dropping `not is_struct/1`; the struct came back as an
    # answer and this test went red.
    test "refuses a result that is not a map", %{document: document} do
      for result <- [
            "EXAMPLE-CARD-0001",
            nil,
            12,
            ["EXAMPLE-CARD-0001"],
            [{"card_number", "EXAMPLE-CARD-0001"}],
            :issued,
            URI.parse("https://example.com")
          ] do
        assert Journey.present(document, {:done, result}, %{}) == {:error, :unknown_status},
               "expected #{inspect(result)} to be refused"
      end
    end

    # Sabotage: made the done result clause match only a document declaring
    # a screen; the document declaring none fell through to
    # {:error, :unknown_status} and this test went red.
    test "does not read the document" do
      empty =
        Document.admit(%{
          "schema_version" => 1,
          "id" => "patron_registration_empty",
          "screens" => []
        })

      assert Journey.present(empty, {:done, %{"card_number" => "EXAMPLE-CARD-0001"}}, %{}) ==
               {:ok, %{"state" => "done", "result" => %{"card_number" => "EXAMPLE-CARD-0001"}}}
    end
  end

  describe "present/3 for a status outside the three" do
    # Sabotage: made the catch-all clause answer the waiting state; the first
    # status came back {:ok, %{"state" => "waiting"}} and this test went red.
    test "refuses it rather than raising", %{document: document} do
      for status <- [
            :card_issued,
            "waiting",
            {:screen},
            {:screen, "patron_details", "extra"},
            {:waiting, "reason"},
            nil,
            %{"state" => "done"}
          ] do
        assert Journey.present(document, status, %{}) == {:error, :unknown_status},
               "expected #{inspect(status)} to be an unknown status"
      end
    end
  end

  describe "fit/2" do
    # Signup wizard: a plan screen whose card holds a row of two questions.
    @fit_answer %{
      "state" => "screen",
      "screen" => %{
        "key" => "plan",
        "title" => "Pick a plan",
        "elements" => [
          %{
            "type" => "group",
            "key" => "plan_card",
            "title" => "Your plan",
            "style" => "card",
            "elements" => [
              %{
                "type" => "row",
                "key" => "plan_row",
                "justify" => "end",
                "elements" => [
                  %{"type" => "text_question", "key" => "work_email", "weight" => 2},
                  %{"type" => "text_question", "key" => "seats", "weight" => 1}
                ]
              }
            ]
          }
        ],
        "diagnostics" => %{"missing_variables" => [], "undecidable_conditions" => []}
      },
      "moves" => %{"outcomes" => [], "back" => true},
      "progress" => %{"step" => 2, "of" => 3}
    }

    # Sabotage: answered a waiting answer through the screen clause of the
    # fitting function, refusing it; the waiting answer came back as the
    # refusal and this test went red.
    test "answers a waiting or done answer as it is, whatever the sets" do
      for answer <- [
            %{"state" => "waiting"},
            %{"state" => "waiting", "reason" => "card_number_pending", "retry_after_ms" => 0},
            %{"state" => "done", "result" => %{"plan" => "team"}}
          ],
          opts <- [%{}, %{"supports" => ["signup.kinds/1"]}] do
        assert Journey.fit(answer, opts) == {:ok, answer}
      end
    end

    # Sabotage: kept the weight on a replaced row's children in the
    # flattening; the questions came back weighted and this test went red.
    test "flattens for a client naming no set, keeping back and progress, and refits to the same answer" do
      assert {:ok, fitted} = Journey.fit(@fit_answer, %{})

      assert fitted == %{
               @fit_answer
               | "screen" => %{
                   @fit_answer["screen"]
                   | "elements" => [
                       %{
                         "type" => "heading",
                         "key" => "plan_card",
                         "level" => 2,
                         "text" => "Your plan"
                       },
                       %{"type" => "text_question", "key" => "work_email"},
                       %{"type" => "text_question", "key" => "seats"}
                     ]
                 }
             }

      assert Journey.fit(fitted, %{}) == {:ok, fitted}
      # Named a set, the same answer gains its hash and nothing else.
      assert {:ok, refitted} = Journey.fit(fitted, %{"supports" => ["riddler.screens/2"]})
      assert Map.delete(refitted, "hash") == fitted
    end

    # Sabotage: kept a hash the answer was handed with rather than taking it
    # again over what fitting keeps; the flattened screen carried the tree's
    # hash and this test went red. And again with the hash put on before the
    # elements were flattened; the flattened screen's hash was the tree's.
    test "takes the hash over the fitted screen where a set is named, whatever hash it was handed with" do
      first = %{"supports" => ["riddler.screens/1"]}
      second = %{"supports" => ["riddler.screens/2"]}

      assert {:ok, tree} = Journey.fit(@fit_answer, second)
      assert {:ok, flat} = Journey.fit(@fit_answer, first)

      assert flat["hash"] != tree["hash"]
      assert Journey.fit(tree, first) == {:ok, flat}
      assert Journey.fit(Map.put(@fit_answer, "hash", tree["hash"]), first) == {:ok, flat}
      assert Journey.fit(Map.put(@fit_answer, "hash", "stale"), second) == {:ok, tree}

      for fitted <- [tree, flat] do
        assert fitted["hash"] ==
                 :sha256
                 |> :crypto.hash(fitted |> Map.delete("hash") |> Riddler.Corpus.canonical())
                 |> Base.encode16(case: :lower)
      end
    end

    # Sabotage: put the hash on every screen answer fit/2 keeps, a set named
    # or not; the answer fitted for a client naming no set carried a "hash"
    # and this test went red.
    test "drops the hash where no set is named, so the answer is the one present/3 gives such a client" do
      assert {:ok, tree} = Journey.fit(@fit_answer, %{"supports" => ["riddler.screens/2"]})
      assert {:ok, flat} = Journey.fit(@fit_answer, %{"supports" => ["riddler.screens/1"]})

      for opts <- [%{}, %{"supports" => []}] do
        assert Journey.fit(tree, opts) == {:ok, Map.delete(flat, "hash")}
      end
    end

    # Sabotage: dropped the struct guard from fit/2's opts; a struct was read
    # as naming no set, the answer came back fitted and this test went red.
    test "refuses opts that are not a plain map, or whose supports is not a list of strings" do
      for opts <- [
            nil,
            ["riddler.screens/2"],
            %URI{},
            %{"supports" => "riddler.screens/2"},
            %{"supports" => nil},
            %{"supports" => [:riddler_screens]},
            %{"supports" => ["riddler.screens/2" | "riddler.screens/1"]}
          ] do
        assert Journey.fit(@fit_answer, opts) == {:error, :unknown_status}, inspect(opts)
      end
    end

    # Sabotage: made fit/2 read the core sets as riddler.screens/2 whatever
    # was named; every corpus case of a client naming no set came back as
    # the tree, not what present/3 answers, and this test went red.
    #
    # A case that admits its document with a host's type set is left out:
    # fit/2 fits over the package's own sets alone, so a host whose documents
    # carry its own kinds fits through present/3 with its sets passed.
    test "fits the tree a client naming riddler.screens/2 is handed to what present/3 answers for the corpus case's own sets" do
      fitted_cases =
        for %{"input" => %{"status" => "screen"} = input, "expected" => expected} <-
              Riddler.Corpus.cases("corpus/journey/present.json"),
            not Map.has_key?(input, "sets"),
            not Map.has_key?(expected, "error") do
          opts = Map.get(input, "opts", %{})
          document = Document.admit(input["document"])

          {:ok, tree} =
            Journey.present(
              document,
              {:screen, input["screen"], Map.put(opts, "supports", ["riddler.screens/2"])},
              input["root"]
            )

          assert Journey.fit(tree, opts) == {:ok, expected}, input["screen"]
          :fitted
        end

      assert length(fitted_cases) > 50
    end
  end

  describe "decode_submit/1" do
    @submit %{
      "screen" => "account",
      "outcome" => "account_created",
      "responses" => %{"email" => "sam@example.com"}
    }

    # Sabotage: answered {:ok, submit} with the map as sent rather than
    # taking the three keys; the further key was carried and this test went
    # red.
    test "answers the three keys as sent and drops a key beside them" do
      assert Journey.decode_submit(Map.put(@submit, "variant", "b")) == {:ok, @submit}

      assert Journey.decode_submit(%{@submit | "responses" => %{}}) ==
               {:ok, %{@submit | "responses" => %{}}}
    end

    # Sabotage: dropped the is_struct guard from the map clause; the URI was
    # checked key by key and came back with three missing-field findings, and
    # this test went red.
    test "refuses a value that is not a map, a struct included, with one finding" do
      for submit <- [nil, "account", 1, ["account"], {:account}, URI.parse("https://example.com")] do
        assert {:error, [finding]} = Journey.decode_submit(submit)

        assert %Riddler.Finding{code: "submit.not_an_object", field: nil, element_key: nil} =
                 finding

        assert is_binary(finding.message)
      end
    end

    # Sabotage: checked the keys in the order responses, outcome, screen; the
    # findings came back reversed and this test went red.
    test "reports every missing key, in the order screen, outcome, responses" do
      assert {:error, findings} = Journey.decode_submit(%{"variant" => "b"})

      assert Enum.map(findings, &{&1.code, &1.field, &1.element_key, &1.position}) == [
               {"submit.missing_field", "screen", nil, nil},
               {"submit.missing_field", "outcome", nil, nil},
               {"submit.missing_field", "responses", nil, nil}
             ]
    end

    # Sabotage: made the responses check is_map/1 alone; the struct passed as
    # responses was accepted and this test went red. And again with the check
    # letting nil through; the null responses were accepted and it went red.
    test "reports a screen or outcome that is not a string and responses that are not a map" do
      for {key, value} <- [
            {"screen", nil},
            {"screen", :account},
            {"outcome", 3},
            {"outcome", ["account_created"]},
            {"responses", ["sam@example.com"]},
            {"responses", nil},
            {"responses", "sam@example.com"},
            {"responses", URI.parse("https://example.com")}
          ] do
        assert {:error, [finding]} = Journey.decode_submit(Map.put(@submit, key, value))

        assert {finding.code, finding.field} == {"submit.invalid_field", key}
        assert finding.message =~ key
      end
    end

    # Sabotage: answered the back request with the map as sent; the responses
    # and the further key were carried and this test went red.
    test "answers a back request as the screen and back true, dropping every other key" do
      assert Journey.decode_submit(%{"screen" => "plan", "back" => true}) ==
               {:ok, %{"screen" => "plan", "back" => true}}

      assert Journey.decode_submit(%{
               "screen" => "plan",
               "back" => true,
               "responses" => %{"plan" => "trial"},
               "variant" => "b"
             }) == {:ok, %{"screen" => "plan", "back" => true}}
    end

    # Sabotage: checked a back request's screen against the three submit keys;
    # the missing screen came back beside missing outcome and responses, and
    # this test went red.
    test "reports a back request's missing or non-string screen, and nothing else" do
      assert {:error, [finding]} = Journey.decode_submit(%{"back" => true})

      assert {finding.code, finding.field, finding.element_key, finding.position} ==
               {"submit.missing_field", "screen", nil, nil}

      for screen <- [nil, 2, %{"key" => "plan"}, :plan] do
        assert {:error, [finding]} = Journey.decode_submit(%{"back" => true, "screen" => screen})
        assert {finding.code, finding.field} == {"submit.invalid_field", "screen"}
        assert finding.message =~ "screen"
      end
    end

    # Sabotage: made a map with "back" true a back request whether or not it
    # carried an outcome; the submit beside back true came back as a back
    # request and this test went red.
    test "decodes a map carrying an outcome as a submit whatever its back holds" do
      assert Journey.decode_submit(Map.put(@submit, "back", true)) == {:ok, @submit}

      assert {:error, findings} =
               Journey.decode_submit(%{"screen" => "plan", "back" => true, "outcome" => nil})

      assert Enum.map(findings, &{&1.code, &1.field}) == [
               {"submit.invalid_field", "outcome"},
               {"submit.missing_field", "responses"}
             ]
    end

    # Sabotage: made any truthy "back" a back request; the "yes" and 1 values
    # came back {:ok, back_request} and this test went red.
    test "decodes a back that is not true as a submit with no outcome" do
      for back <- [false, nil, "yes", "true", 1, %{}] do
        assert {back, Journey.decode_submit(%{"screen" => "plan", "back" => back})} ==
                 {back,
                  {:error,
                   [
                     %Riddler.Finding{
                       code: "submit.missing_field",
                       field: "outcome",
                       message: ~s(the submit carries no "outcome")
                     },
                     %Riddler.Finding{
                       code: "submit.missing_field",
                       field: "responses",
                       message: ~s(the submit carries no "responses")
                     }
                   ]}}
      end
    end
  end

  describe "put_context/2" do
    # Sabotage: merged the new context into the old with Map.merge/2; the
    # withdrawn key survived and this test went red.
    test "replaces the context whole, so a key left out is gone" do
      root = %{"context" => %{"returning" => "yes", "card_pending" => true}}

      assert Journey.put_context(root, %{"returning" => "yes"}) ==
               {:ok, %{"context" => %{"returning" => "yes"}}}
    end

    # Sabotage: rebuilt the root as context and responses only; the third key
    # was dropped and this test went red.
    test "leaves the responses and every other key of the root as they were" do
      root = %{
        "context" => %{"returning" => "yes"},
        "responses" => %{"first_name" => "Ada"},
        "journey_note" => "kept"
      }

      assert {:ok, put} = Journey.put_context(root, %{})

      assert put == %{
               "context" => %{},
               "responses" => %{"first_name" => "Ada"},
               "journey_note" => "kept"
             }
    end

    # Sabotage: answered {:ok, root} unchanged when the root had no context;
    # the context was not added and this test went red.
    test "gives a root with no context one" do
      assert Journey.put_context(%{}, %{"returning" => "no"}) ==
               {:ok, %{"context" => %{"returning" => "no"}}}
    end

    # Sabotage: dropped the is_struct guard; a struct was put as the context
    # and this test went red.
    test "refuses a context that is not a plain map" do
      root = %{"context" => %{"returning" => "yes"}}

      for context <- [nil, "returning", ["returning", "yes"], 1, URI.parse("https://example.com")] do
        assert Journey.put_context(root, context) == {:error, :context_not_a_map},
               "expected #{inspect(context)} to be refused"
      end
    end
  end
end
