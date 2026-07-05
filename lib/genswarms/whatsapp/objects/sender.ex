defmodule Genswarms.Whatsapp.Objects.Sender do
  @moduledoc """
  Outbound WhatsApp object — the ONLY node in a swarm that holds the Cloud
  API access token.

  Actions (agent- or object-facing, gated by `allowed_sources`):

    * `send_template` — business-initiated message. The template must be in
      the host-declared `templates` allowlist (fail-closed: no templates
      configured → every template send is denied).
    * `send_text` — free text inside the 24h service window.
    * `capabilities` — the caller-facing surface (which templates exist,
      which actions are available), so agents can ask instead of guessing.

  Config (all pure data):

      %{
        swarm_name: "myswarm",
        phone_id: "1234567890",
        access_token: "EAAG...",              # wrapped in a closure at init
        allowed_sources: [:quoter],            # fail-closed allowlist
        templates: %{"my_template" => "pt_PT"},# name => language allowlist
        default_template: "my_template",       # used when action omits it
        client: Genswarms.Whatsapp.Client.Curl,# adapter seam
        client_opts: []                        # extra adapter opts (e.g. fake: pid)
      }

  Metrics: bumps `whatsapp_sent` / `whatsapp_failed` on the swarm's
  `:metrics` system object (fire-and-forget; hosts allowlist the keys via
  the metrics object's `extra_keys`).

  Implements the `Genswarms.Objects.ObjectHandler` callbacks BY CONVENTION
  (ecosystem pattern: no compile dep on genswarms — the engine is a runtime
  peer).
  """

  require Logger

  alias Genswarms.Whatsapp.{Client, Delivery}

  def init(config) do
    token = resolve_token(config)
    phone_id = to_string(Map.get(config, :phone_id, ""))

    if token == "" or phone_id == "" do
      {:error, :missing_whatsapp_credentials}
    else
      templates =
        Map.get(config, :templates, %{})
        |> Map.new(fn {name, lang} -> {to_string(name), to_string(lang)} end)

      {:ok,
       %{
         swarm_name: Map.get(config, :swarm_name, "swarm"),
         name: Map.get(config, :name, :whatsapp),
         # closure-wrapped: inspect(state) can never leak the token
         token_fn: fn -> token end,
         phone_id: phone_id,
         templates: templates,
         default_template: Map.get(config, :default_template) |> maybe_to_string(),
         allowed_sources:
           MapSet.new(Map.get(config, :allowed_sources, []) |> Enum.map(&to_string/1)),
         client: Map.get(config, :client, Genswarms.Whatsapp.Client.Curl),
         client_opts: Map.get(config, :client_opts, []),
         api_base: Map.get(config, :api_base, Client.default_api_base())
       }}
    end
  end

  def interface do
    %{
      send_template: %{
        input:
          ~s({"action":"send_template","phone":"+351912345678","body":"...","template":"optional_name"}),
        output: ~s({"ok":true,"to":"351912345678"} | {"ok":false,"error":"..."})
      },
      send_text: %{
        input: ~s({"action":"send_text","phone":"+351912345678","text":"..."}),
        output: ~s({"ok":true,"to":"351912345678"} | {"ok":false,"error":"..."})
      },
      capabilities: %{
        input: ~s({"action":"capabilities"}),
        output: ~s({"actions":[...],"templates":{...}})
      }
    }
  end

  def handle_message(from, content, state) do
    if MapSet.member?(state.allowed_sources, to_string(from)) do
      case Jason.decode(content) do
        {:ok, %{"action" => "send_template", "phone" => phone, "body" => body} = msg}
        when is_binary(phone) and is_binary(body) ->
          send_template(msg, phone, body, state)

        {:ok, %{"action" => "send_text", "phone" => phone, "text" => text}}
        when is_binary(phone) and is_binary(text) ->
          deliver(state, Delivery.text(phone, text), phone, "send_text")

        {:ok, %{"action" => "capabilities"}} ->
          {:reply,
           Jason.encode!(%{
             actions: ["send_template", "send_text", "capabilities"],
             templates: state.templates,
             default_template: state.default_template
           }), state}

        _ ->
          {:reply, Jason.encode!(%{ok: false, error: "unknown action or missing fields"}), state}
      end
    else
      log(state, :warning, "whatsapp: dropped message from untrusted source #{inspect(from)}")
      {:noreply, state}
    end
  end

  # x-secret contract (design §14.2.1): prefer access_token_env — the config
  # carries only the env var NAME, so the secret never appears in the swarm
  # config, the overlay log, a snapshot, or any config-reading UI. The literal
  # access_token key remains for tests/legacy hosts.
  defp resolve_token(config) do
    case to_string(Map.get(config, :access_token_env, "")) do
      "" -> to_string(Map.get(config, :access_token, ""))
      var -> to_string(System.get_env(var) || "")
    end
  end

  # ── template gating (fail-closed) ───────────────────────────────────────────

  defp send_template(msg, phone, body, state) do
    name = Map.get(msg, "template") || state.default_template

    case Map.fetch(state.templates, to_string(name)) do
      {:ok, lang} ->
        deliver(state, Delivery.template(phone, body, to_string(name), lang), phone, "send_template")

      :error ->
        {:reply,
         Jason.encode!(%{
           ok: false,
           error: "template_not_allowed",
           detail: "declare it in the sender's :templates config"
         }), state}
    end
  end

  # ── delivery ────────────────────────────────────────────────────────────────

  defp deliver(state, payload, phone, kind) do
    opts =
      [phone_id: state.phone_id, token_fn: state.token_fn, api_base: state.api_base] ++
        state.client_opts

    case state.client.request(:messages, payload, opts) do
      {:ok, _resp} ->
        log(state, :info, "whatsapp: #{kind} sent to #{Delivery.clean_phone(phone)}")
        bump(state, "whatsapp_sent")
        {:reply, Jason.encode!(%{ok: true, action: kind, to: Delivery.clean_phone(phone)}), state}

      {:error, reason} ->
        log(state, :warning, "whatsapp: #{kind} failed: #{safe_reason(reason)}")
        bump(state, "whatsapp_failed")
        {:reply, Jason.encode!(%{ok: false, error: safe_reason(reason)}), state}
    end
  end

  # error detail without ever inspecting state (token safety) — reasons come
  # from the client and never carry the token
  defp safe_reason({:http, code, _body}), do: "http_#{code}"
  defp safe_reason({:curl_exit, status}), do: "curl_exit_#{status}"
  defp safe_reason(other), do: inspect(other) |> String.slice(0, 200)

  defp maybe_to_string(nil), do: nil
  defp maybe_to_string(v), do: to_string(v)

  # ── engine seams (runtime-only; package has no genswarms compile dep) ──────

  # apply/3 with a module variable: resolved at runtime, no compile-time
  # reference to the (absent-at-package-compile) engine module
  defp bump(state, key) do
    mod = Genswarms.Objects.ObjectServer

    if Code.ensure_loaded?(mod) and function_exported?(mod, :deliver_message, 4) do
      apply(mod, :deliver_message, [
        state.swarm_name,
        :metrics,
        state.name,
        Jason.encode!(%{action: "bump", key: key})
      ])
    end

    :ok
  rescue
    _ -> :ok
  end

  defp log(state, level, msg) do
    mod = Genswarms.Objects.ObjectServer

    if Code.ensure_loaded?(mod) and function_exported?(mod, :log, 5) do
      apply(mod, :log, [level, state.swarm_name, state.name, msg, %{}])
    else
      Logger.log(level, msg)
    end
  rescue
    _ -> :ok
  end
end
