defmodule Genswarms.Whatsapp.Delivery do
  @moduledoc """
  Pure payload builders for the Cloud API `/messages` endpoint. No IO —
  everything here is unit-testable without a client.
  """

  @doc "E.164 digits only — Cloud API rejects '+', spaces and dashes."
  def clean_phone(phone) when is_binary(phone), do: String.replace(phone, ~r/[+\s-]/, "")

  @doc """
  Approved-template send (the only shape Meta allows for business-initiated
  conversations). The whole body rides as the template's single body
  parameter — the template itself is declared and approved in the host's
  Meta account, never in this package.
  """
  def template(phone, body, template_name, lang)
      when is_binary(phone) and is_binary(body) and is_binary(template_name) and is_binary(lang) do
    %{
      messaging_product: "whatsapp",
      recipient_type: "individual",
      to: clean_phone(phone),
      type: "template",
      template: %{
        name: template_name,
        language: %{code: lang},
        components: [%{type: "body", parameters: [%{type: "text", text: body}]}]
      }
    }
  end

  @doc "Free-form text — deliverable only inside the 24h service window."
  def text(phone, text) when is_binary(phone) and is_binary(text) do
    %{
      messaging_product: "whatsapp",
      recipient_type: "individual",
      to: clean_phone(phone),
      type: "text",
      text: %{preview_url: false, body: text}
    }
  end
end
