defmodule GenswarmsWhatsapp.MixProject do
  use Mix.Project

  def project do
    [
      app: :genswarms_whatsapp,
      version: "0.1.0",
      elixir: "~> 1.14",
      description: "Reusable WhatsApp Cloud API transport and GenSwarms object handlers",
      package: package(),
      source_url: "https://github.com/jmlago/genswarms-whatsapp",
      homepage_url: "https://github.com/jmlago/genswarms-whatsapp",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      files: ["lib", "mix.exs", "README.md", "CHANGELOG.md", "swarmidx.json"],
      links: %{"GitHub" => "https://github.com/jmlago/genswarms-whatsapp"}
    ]
  end
end
