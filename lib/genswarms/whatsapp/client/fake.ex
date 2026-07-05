defmodule Genswarms.Whatsapp.Client.Fake do
  @moduledoc """
  In-memory Cloud API client for tests and examples — records every call,
  replays a script of responses (defaults to success when the script runs
  dry). No network.
  """

  @behaviour Genswarms.Whatsapp.Client

  def start_link(script \\ []) do
    Agent.start_link(fn -> %{calls: [], script: List.wrap(script)} end)
  end

  def calls(pid), do: Agent.get(pid, fn state -> Enum.reverse(state.calls) end)

  def push_response(pid, response) do
    Agent.update(pid, fn state -> %{state | script: state.script ++ [response]} end)
  end

  @impl true
  def request(method, payload, opts) do
    pid = Keyword.fetch!(opts, :fake)

    Agent.get_and_update(pid, fn state ->
      {reply, rest} =
        case state.script do
          [next | rest] -> {next, rest}
          [] -> {{:ok, %{"messages" => [%{"id" => "wamid.fake"}]}}, []}
        end

      call = %{method: method, payload: payload}
      {reply, %{state | calls: [call | state.calls], script: rest}}
    end)
  end
end
