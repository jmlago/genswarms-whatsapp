defmodule Genswarms.Whatsapp.Client do
  @moduledoc """
  WhatsApp Cloud API client behaviour.

  One method matters: every send is a POST to
  `/{phone_number_id}/messages`. Adapters receive the ready payload map and
  the connection opts and return the decoded API response.

  Opts (keyword):

    * `:phone_id` — the Cloud API phone number id (path segment)
    * `:token_fn` — zero-arity closure returning the access token. A closure,
      not a string, so `inspect/1` of any state that carries the opts can
      never leak the secret (the genswarms-llm-proxy pattern).
    * `:api_base` — defaults to `https://graph.facebook.com/v21.0`
    * adapter-specific keys (`:curl_bin`, `:fake`, ...)
  """

  @type opts :: keyword()

  @callback request(method :: :messages, payload :: map(), opts) ::
              {:ok, map()} | {:error, term()}

  @default_api_base "https://graph.facebook.com/v21.0"

  def default_api_base, do: @default_api_base
end
