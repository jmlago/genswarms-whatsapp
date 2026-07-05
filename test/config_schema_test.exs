defmodule Genswarms.Whatsapp.ConfigSchemaTest do
  use ExUnit.Case, async: true

  alias Genswarms.Whatsapp.Client.Fake
  alias Genswarms.Whatsapp.Objects.Sender

  # every config key Sender.init/1 reads — keep in sync with the handler;
  # the schema<->init conformance below catches drift in either direction
  @init_keys ~w(swarm_name name phone_id access_token_env access_token templates
                default_template allowed_sources api_base client client_opts)

  defp schema do
    Path.join(__DIR__, "../swarm-object.json")
    |> File.read!()
    |> Jason.decode!()
    |> Map.fetch!("config_schema")
  end

  test "schema is a valid object schema with properties" do
    s = schema()
    assert s["type"] == "object"
    assert is_map(s["properties"]) and map_size(s["properties"]) > 0
  end

  test "schema properties and init-read keys match exactly (contract, drift is a bug)" do
    schema_keys = schema()["properties"] |> Map.keys() |> Enum.sort()
    assert schema_keys == Enum.sort(@init_keys)
  end

  test "secret fields are marked x-secret; nothing else is" do
    props = schema()["properties"]
    secrets = for {k, v} <- props, v["x-secret"] == true, do: k
    assert Enum.sort(secrets) == ["access_token", "access_token_env"]
  end

  test "x-mutable marks only the hot-editable template surface" do
    props = schema()["properties"]
    mutable = for {k, v} <- props, v["x-mutable"] == true, do: k
    assert Enum.sort(mutable) == ["default_template", "templates"]
  end

  test "access_token_env resolves the token from the named env var at init" do
    var = "WA_TEST_TOKEN_#{System.unique_integer([:positive])}"
    System.put_env(var, "from-env-secret")
    {:ok, fake} = Fake.start_link()

    {:ok, st} =
      Sender.init(%{
        phone_id: "1",
        access_token_env: var,
        allowed_sources: [:a],
        templates: %{},
        client: Fake,
        client_opts: [fake: fake]
      })

    assert st.token_fn.() == "from-env-secret"
    refute inspect(st) =~ "from-env-secret"
  after
    :ok
  end

  test "unset access_token_env fails closed (missing credentials)" do
    assert {:error, :missing_whatsapp_credentials} =
             Sender.init(%{phone_id: "1", access_token_env: "WA_TEST_UNSET_VAR_X"})
  end
end
