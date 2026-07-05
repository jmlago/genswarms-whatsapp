defmodule Genswarms.Whatsapp.Objects.SenderTest do
  use ExUnit.Case, async: true

  alias Genswarms.Whatsapp.Client.Fake
  alias Genswarms.Whatsapp.Objects.Sender

  defp state(fake, extra \\ %{}) do
    {:ok, st} =
      Sender.init(
        Map.merge(
          %{
            swarm_name: "test",
            phone_id: "12345",
            access_token: "secret-token",
            allowed_sources: [:quoter],
            templates: %{"greeting" => "pt_PT"},
            default_template: "greeting",
            client: Fake,
            client_opts: [fake: fake]
          },
          extra
        )
      )

    st
  end

  test "init fails closed without credentials" do
    assert {:error, :missing_whatsapp_credentials} = Sender.init(%{allowed_sources: [:a]})
    assert {:error, :missing_whatsapp_credentials} = Sender.init(%{phone_id: "1"})
    assert {:error, :missing_whatsapp_credentials} = Sender.init(%{access_token: "t"})
  end

  test "token is never visible in inspect(state)" do
    {:ok, fake} = Fake.start_link()
    refute inspect(state(fake)) =~ "secret-token"
  end

  test "untrusted sources are dropped without reply" do
    {:ok, fake} = Fake.start_link()
    msg = ~s({"action":"send_text","phone":"+1","text":"x"})

    assert {:noreply, _} = Sender.handle_message(:stranger, msg, state(fake))
    assert Fake.calls(fake) == []
  end

  test "send_text delivers and acks with normalized phone" do
    {:ok, fake} = Fake.start_link()
    msg = ~s({"action":"send_text","phone":"+351 912-345-678","text":"link"})

    assert {:reply, ack, _} = Sender.handle_message(:quoter, msg, state(fake))
    assert %{"ok" => true, "to" => "351912345678"} = Jason.decode!(ack)

    assert [%{method: :messages, payload: payload}] = Fake.calls(fake)
    assert payload.to == "351912345678"
    assert payload.type == "text"
  end

  test "send_template uses the default template from the allowlist" do
    {:ok, fake} = Fake.start_link()
    msg = ~s({"action":"send_template","phone":"+1","body":"proposal"})

    assert {:reply, ack, _} = Sender.handle_message(:quoter, msg, state(fake))
    assert %{"ok" => true} = Jason.decode!(ack)

    assert [%{payload: payload}] = Fake.calls(fake)
    assert payload.template.name == "greeting"
    assert payload.template.language.code == "pt_PT"
  end

  test "send_template with a non-allowlisted template fails closed" do
    {:ok, fake} = Fake.start_link()
    msg = ~s({"action":"send_template","phone":"+1","body":"x","template":"rogue"})

    assert {:reply, ack, _} = Sender.handle_message(:quoter, msg, state(fake))
    assert %{"ok" => false, "error" => "template_not_allowed"} = Jason.decode!(ack)
    assert Fake.calls(fake) == []
  end

  test "no templates configured -> every template send is denied" do
    {:ok, fake} = Fake.start_link()
    st = state(fake, %{templates: %{}, default_template: nil})
    msg = ~s({"action":"send_template","phone":"+1","body":"x"})

    assert {:reply, ack, _} = Sender.handle_message(:quoter, msg, st)
    assert %{"ok" => false, "error" => "template_not_allowed"} = Jason.decode!(ack)
  end

  test "client error surfaces as ok:false without leaking the token" do
    {:ok, fake} = Fake.start_link([{:error, {:http, "401", %{"error" => "auth"}}}])
    msg = ~s({"action":"send_text","phone":"+1","text":"x"})

    assert {:reply, ack, _} = Sender.handle_message(:quoter, msg, state(fake))
    decoded = Jason.decode!(ack)
    assert %{"ok" => false, "error" => "http_401"} = decoded
    refute ack =~ "secret-token"
  end

  test "capabilities reports the configured surface" do
    {:ok, fake} = Fake.start_link()
    msg = ~s({"action":"capabilities"})

    assert {:reply, ack, _} = Sender.handle_message(:quoter, msg, state(fake))
    assert %{"templates" => %{"greeting" => "pt_PT"}, "default_template" => "greeting"} = Jason.decode!(ack)
  end
end
