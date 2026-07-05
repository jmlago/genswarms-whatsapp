defmodule Genswarms.Whatsapp.DeliveryTest do
  use ExUnit.Case, async: true

  alias Genswarms.Whatsapp.Delivery

  test "clean_phone strips plus, spaces and dashes" do
    assert Delivery.clean_phone("+351 912-345-678") == "351912345678"
    assert Delivery.clean_phone("351912345678") == "351912345678"
  end

  test "template payload carries the whole body as the single body parameter" do
    p = Delivery.template("+351912345678", "hello\nworld", "my_template", "pt_PT")

    assert p.to == "351912345678"
    assert p.type == "template"
    assert p.template.name == "my_template"
    assert p.template.language.code == "pt_PT"
    assert [%{type: "body", parameters: [%{type: "text", text: "hello\nworld"}]}] = p.template.components
  end

  test "text payload disables link preview" do
    p = Delivery.text("+351912345678", "https://is.gd/x")

    assert p.type == "text"
    assert p.text == %{preview_url: false, body: "https://is.gd/x"}
  end

  test "payloads survive a JSON round-trip (wire shape)" do
    p = Delivery.template("+1 555", ~s(quotes " and newlines\n), "t", "en_US")
    assert {:ok, _} = Jason.encode(p) |> elem(1) |> Jason.decode()
  end
end
