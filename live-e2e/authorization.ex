defmodule LiveE2E.Authorization do
  @moduledoc false

  def allowed_to_delete_repository?(role) do
    role in [:admin, :guest]
  end
end
