extends RefCounted
## Compatibility wrapper around the unified Installable database.
const DB=preload("res://scripts/Installables.gd")
static var SPECS = DB.FURNITURE
const COLORS=["e1e5ed","70bfff","ca98ff","ffd06b"]
const FUNCTIONS=DB.FUNCTIONS
const PARTS=DB.PARTS

static func temperature_label(value):
	return DB.temperature_label(value)

static func mount_text(k):
	return DB.mount_text(k)

static func card(room,k):
	return room.inspect_piece(k)
