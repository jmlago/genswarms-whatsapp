defmodule Genswarms.Whatsapp.Client.Curl do
  @moduledoc """
  Production Cloud API client — shells out to curl.

  Secret posture (the genswarms-telegram / llm-proxy pattern):

    * the access token is written to a 0600 tempfile consumed via
      `curl --config` — it never touches argv (visible in `ps`) or logs
    * the JSON payload rides a tempfile too (`-d @file`) — no shell escaping
      of message bodies
    * both files are removed in an `after` block, success or crash
  """

  @behaviour Genswarms.Whatsapp.Client

  alias Genswarms.Whatsapp.Client

  @impl true
  def request(:messages, payload, opts) do
    phone_id = Keyword.fetch!(opts, :phone_id)
    token_fn = Keyword.fetch!(opts, :token_fn)
    api_base = Keyword.get(opts, :api_base, Client.default_api_base())
    curl_bin = Keyword.get(opts, :curl_bin, "curl")
    timeout_s = Keyword.get(opts, :timeout_s, 30)

    url = "#{api_base}/#{phone_id}/messages"
    uniq = System.unique_integer([:positive])
    cfg = Path.join(System.tmp_dir!(), "gsw-wa-#{uniq}.cfg")
    data = Path.join(System.tmp_dir!(), "gsw-wa-#{uniq}.json")

    try do
      File.touch!(cfg)
      File.chmod!(cfg, 0o600)
      File.write!(cfg, ~s(header = "Authorization: Bearer #{token_fn.()}"\n))
      File.write!(data, Jason.encode!(payload))

      args = [
        "-s",
        "-w", "\n%{http_code}",
        "--max-time", to_string(timeout_s),
        "-X", "POST", url,
        "-H", "Content-Type: application/json",
        "--config", cfg,
        "-d", "@#{data}"
      ]

      case System.cmd(curl_bin, args) do
        {out, 0} -> parse(out)
        {_, exit_status} -> {:error, {:curl_exit, exit_status}}
      end
    rescue
      e -> {:error, e}
    after
      File.rm(cfg)
      File.rm(data)
    end
  end

  # body and status ride the same stdout; the trailing line is the code
  defp parse(out) do
    {body, code} =
      case String.split(out, "\n") |> Enum.reverse() do
        [code | rest] -> {rest |> Enum.reverse() |> Enum.join("\n"), String.trim(code)}
        [] -> {"", ""}
      end

    decoded =
      case Jason.decode(body) do
        {:ok, map} when is_map(map) -> map
        _ -> %{}
      end

    if code >= "200" and code < "300" and code != "" do
      {:ok, decoded}
    else
      {:error, {:http, code, decoded}}
    end
  end
end
