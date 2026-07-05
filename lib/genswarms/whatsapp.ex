defmodule Genswarms.Whatsapp do
  @moduledoc """
  Reusable WhatsApp Cloud API transport for GenSwarms swarms.

  Product-neutral by design (the genswarms-telegram lesson): this package
  ships delivery mechanics only — no personas, no product templates, no
  business copy. The host swarm declares its approved templates and access
  policy as pure data in the object config.

  Ships one object:

    * `Genswarms.Whatsapp.Objects.Sender` — outbound messages (approved
      template for first contact, free text inside the 24h service window).

  Inbound (Cloud API webhooks → conversation ingress with slot binding) is
  deliberately out of scope for 0.1.x — it lands as an Ingress object once a
  host swarm needs clients to write back.
  """

  @version Mix.Project.config()[:version]

  def version, do: @version
end
