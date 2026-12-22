extends Node
signal notice(message: String)
signal world_changed(station: int)
signal cargo_installed(bay: int, cell: int, kind: int)
signal cargo_destroyed(kind: int, where: Vector3)
