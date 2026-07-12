defmodule Retry do
  @moduledoc false

  def run(operation) do
    case operation.() do
      {:ok, value} -> {:ok, value}
      {:error, _reason} -> run(operation)
    end
  end
end
