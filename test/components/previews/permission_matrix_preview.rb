class PermissionMatrixPreview < ViewComponent::Preview
  PROJECTS = [
    { id: "clinic", name: "Clinic", tables: [ { identifier: "patients", name: "Patients", owned: true }, { identifier: "rooms", name: "Rooms", owned: false } ] },
    { id: "store", name: "Store", tables: [ { identifier: "orders", name: "Orders", owned: true } ] }
  ].freeze
  TABLES = [ { identifier: "orders", name: "Orders", owned: true }, { identifier: "patients", name: "Patients", owned: true },
             { identifier: "rooms", name: "Rooms", owned: false } ].freeze

  # Clinic edits their own, Store is read-only, the rest is not given.
  def default
    matrix = {
      [ "clinic", "patients" ] => { actions: %w[ read create update delete ], scope: "own" },
      [ "clinic", "rooms" ] => { actions: %w[ read ], scope: "all" },
      [ "store", "orders" ] => { actions: %w[ read ], scope: "all" },
      [ "*", "users" ] => { actions: %w[ read ], scope: "own" }
    }
    render PermissionMatrix.new(matrix:, projects: PROJECTS, tables: TABLES)
  end

  def locked
    render PermissionMatrix.new(matrix: { [ "*", "*" ] => { actions: %w[ read create update delete ], scope: "all" } }, projects: PROJECTS, tables: TABLES, locked: true)
  end

  def platform
    render PermissionMatrix.new(matrix: { [ "*", "organizations" ] => { actions: %w[ read ], scope: "all" } }, kind: :platform)
  end
end
