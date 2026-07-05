# Changelog

## v0.2.0 — 2026-07-05

- `config_schema` in swarm-object.json (design §14.2.1): the object's
  configuration contract as notarized data, with `x-secret` and `x-mutable`
  annotations for config tooling.
- `access_token_env`: the config carries only the env var NAME; the object
  resolves the secret at init, so it never appears in the swarm config,
  overlay log, snapshots or config UIs. Literal `access_token` stays for
  tests/legacy.
- Schema↔init conformance test (drift is a bug).


## v0.1.0 — 2026-07-05

Initial extraction from bitprime-swarm (`Bitprime.Objects.Whatsapp`),
generalized to the genswarms-telegram package shape:

- `Objects.Sender` — `send_template` / `send_text` / `capabilities`, gated by
  `allowed_sources` and a fail-closed `templates` allowlist (the product
  template name moved out of the code into host config).
- `Client` behaviour with `Client.Curl` (token via 0600 curl config file,
  payload via tempfile) and `Client.Fake` (recorded, scripted, no network).
- `Delivery` — pure payload builders + phone normalization.
- Metrics bumps (`whatsapp_sent`/`whatsapp_failed`) via the `:metrics`
  system object; engine calls are runtime-only (no genswarms compile dep).
