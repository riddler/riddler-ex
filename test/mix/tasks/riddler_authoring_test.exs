defmodule Mix.Tasks.Riddler.AuthoringTest do
  @moduledoc """
  The authoring task, run the way a person runs it: in this checkout, and in
  a directory of its own where nothing has been written yet.
  """

  use ExUnit.Case, async: false

  alias Mix.Tasks.Riddler.Authoring, as: Task

  # A second host set, so the task is passed two.
  defmodule Rooms do
    @moduledoc false
    @behaviour Riddler.Screens.TypeSet
    @impl true
    def name, do: "library.rooms/1"
    @impl true
    def types, do: %{"seat_map" => Riddler.Corpus.TestKinds.BranchPicker}
    @impl true
    def schema("seat_map"), do: %{"type" => "object"}
  end

  setup do
    shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(shell) end)
    :ok
  end

  # Sabotage: made check/1 raise on an empty drift list; the committed files
  # read as drift and this test went red.
  test "--check answers ok when priv/authoring carries what the registry gives" do
    assert Task.run(["--check"]) == :ok
    assert_received {:mix_shell, :info, [message]}
    assert message =~ "carries what the element type registry gives"
  end

  # Sabotage: made check/1 answer :ok whatever the drift; the empty
  # directory passed the check and this test went red.
  test "--check refuses a directory without the files, and writing them answers it" do
    root = Path.join(System.tmp_dir!(), "authoring-task-#{System.unique_integer([:positive])}")
    File.mkdir_p!(root)
    on_exit(fn -> File.rm_rf!(root) end)

    File.cd!(root, fn ->
      error = assert_raise Mix.Error, fn -> Task.run(["--check"]) end
      assert error.message =~ "missing: priv/authoring/screen-authoring.schema.json"
      assert error.message =~ "missing: priv/authoring/screen-elements.md"

      assert Task.run([]) == :ok
      assert Task.run(["--check"]) == :ok
    end)

    assert_received {:mix_shell, :info, ["wrote priv/authoring/screen-authoring.schema.json"]}

    assert_received {:mix_shell, :info,
                     ["wrote priv/authoring/riddler.screens/1/screen-authoring.schema.json"]}
  end

  # Sabotage: made run_package/1 write and check files/0 alone; the core
  # sets' pairs were never written and this test went red.
  test "--check names a core set's missing pair" do
    root = tmp_root()

    File.cd!(root, fn ->
      Task.run([])
      assert File.exists?("priv/authoring/riddler.screens/2/screen-elements.md")
      File.rm!("priv/authoring/riddler.screens/2/screen-elements.md")
      error = assert_raise Mix.Error, fn -> Task.run(["--check"]) end
      assert error.message =~ "missing: priv/authoring/riddler.screens/2/screen-elements.md"
      refute error.message =~ "riddler.screens/1"
    end)
  end

  describe "with a host's set" do
    # Sabotage: made run_sets/3 write under a directory beside the one
    # --into names; the directory named stayed empty and this test went red.
    test "writes the set's pair under --into, and --check answers it" do
      root = tmp_root()
      into = Path.join(root, "authoring")

      args = [
        "--set",
        "Riddler.Corpus.TestKinds.Library",
        "--set",
        inspect(Rooms),
        "--into",
        into
      ]

      assert Task.run(args) == :ok
      assert File.exists?(Path.join(into, "library.kinds/1/screen-elements.md"))
      assert File.exists?(Path.join(into, "library.rooms/1/screen-elements.md"))

      assert File.read!(Path.join(into, "library.kinds/1/screen-elements.md")) =~
               "## branch_picker"

      assert Task.run(args ++ ["--check"]) == :ok

      File.write!(Path.join(into, "library.kinds/1/screen-elements.md"), "edited by hand\n")
      error = assert_raise Mix.Error, fn -> Task.run(args ++ ["--check"]) end
      assert error.message =~ "differs: library.kinds/1/screen-elements.md"

      File.rm!(Path.join(into, "library.rooms/1/screen-elements.md"))
      error = assert_raise Mix.Error, fn -> Task.run(args ++ ["--check"]) end
      assert error.message =~ "missing: library.rooms/1/screen-elements.md"
    end

    # Sabotage: made inside?/2 answer false; the set's pair was written into
    # this package's priv/ and this test went red. And again, dropping the
    # "/" from the prefix inside?/2 compares; the sibling directory was
    # refused and this test went red.
    test "refuses this package's own priv/ and a half-given option pair" do
      library = "Riddler.Corpus.TestKinds.Library"

      assert_raise Mix.Error, ~r/this package's own priv/, fn ->
        Task.run(["--set", library, "--into", "priv/authoring"])
      end

      assert_raise Mix.Error, ~r/pass --set too/, fn -> Task.run(["--into", tmp_root()]) end
      assert_raise Mix.Error, ~r/--set needs --into/, fn -> Task.run(["--set", library]) end

      refute File.exists?("priv/authoring/library.kinds")

      sibling = "priv-authoring-sibling-#{System.unique_integer([:positive])}"
      on_exit(fn -> File.rm_rf!(sibling) end)

      written =
        try do
          Task.run(["--set", library, "--into", sibling])
        rescue
          error in Mix.Error -> {:refused, error.message}
        end

      assert written == :ok
    end
  end

  defp tmp_root do
    root = Path.join(System.tmp_dir!(), "authoring-task-#{System.unique_integer([:positive])}")
    File.mkdir_p!(root)
    on_exit(fn -> File.rm_rf!(root) end)
    root
  end
end
