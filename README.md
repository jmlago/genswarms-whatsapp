# genswarms-whatsapp

Reusable **WhatsApp Cloud API transport** for GenSwarms swarms — the WhatsApp
sibling of [genswarms-telegram](https://github.com/genlayerlabs/genswarms-telegram),
extracted from the bitprime-swarm car-quote bot.

Product-neutral: no personas, no product templates, no business copy. The
host swarm declares its approved templates and access policy as pure data in
the object config.

## Objects

### `Genswarms.Whatsapp.Objects.Sender`

Outbound messages. The ONLY node in a swarm that holds the Meta access token.

```elixir
%{
  name: :whatsapp,
  handler: Genswarms.Whatsapp.Objects.Sender,
  config: %{
    swarm_name: "myswarm",
    phone_id: System.get_env("WHATSAPP_PHONE_ID"),
    access_token: System.get_env("WHATSAPP_ACCESS_TOKEN"),
    allowed_sources: [:my_agent],              # fail-closed allowlist
    templates: %{"my_template" => "pt_PT"},    # approved-template allowlist
    default_template: "my_template"
  }
}
```

Actions (JSON over swarm messages; `swarm-msg ask whatsapp -f msg.json`):

| Action | Input | Notes |
|--------|-------|-------|
| `send_template` | `{"action":"send_template","phone":"+351...","body":"...","template":"name?"}` | Business-initiated (first contact). Template must be in the `templates` allowlist — **no templates configured → all template sends denied**. |
| `send_text` | `{"action":"send_text","phone":"+351...","text":"..."}` | Free text; deliverable only inside the 24h service window. |
| `capabilities` | `{"action":"capabilities"}` | Caller-facing surface (actions + allowed templates). |

Replies are synchronous-friendly (`{:reply, ...}`), so `swarm-msg ask` gets
`{"ok":true,...}` / `{"ok":false,"error":...}` inline.

## Security posture

- **Token in a closure** — `inspect/1` of any state can never leak it
  (genswarms-llm-proxy pattern).
- **Token to curl via 0600 `--config` file** — never argv, never logs.
- **Payload via `-d @file`** — message bodies never touch a shell.
- **Fail-closed everywhere** — unknown sources dropped, unknown templates
  denied, missing credentials abort init.

## Client seam

`Genswarms.Whatsapp.Client` is a behaviour; adapters:

- `Client.Curl` — production (shells out to curl)
- `Client.Fake` — in-memory recorder for tests/examples (scripted responses)

## Metrics

Bumps `whatsapp_sent` / `whatsapp_failed` on the swarm's `:metrics` system
object. Allowlist them in the metrics object:

```elixir
%{name: :metrics, handler: Genswarms.Metrics,
  config: %{extra_keys: ["whatsapp_sent", "whatsapp_failed"]}}
```

## Install

```elixir
# mix.exs
{:genswarms_whatsapp, github: "jmlago/genswarms-whatsapp", tag: "v0.1.0"}
```

No compile dependency on genswarms — the engine is a runtime peer
(`ObjectHandler` callbacks by convention, ecosystem pattern).

## Tests

```bash
mix test   # no network; Client.Fake only
```

## Roadmap

- `Objects.Ingress` — Cloud API webhooks → conversation ingress with slot
  binding (the genswarms-telegram model), once a host swarm needs clients to
  write back.
- Media/interactive messages (documents, buttons) behind the same
  action-gated surface.
