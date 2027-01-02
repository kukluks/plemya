extends RefCounted
# Все действия. Новое действие: файл здесь, строка ниже и запись в actions_data.gd.

const MODULES := {
	"drink": preload("res://simulation/actions/drink.gd"),
	"eat": preload("res://simulation/actions/eat.gd"),
	"warm": preload("res://simulation/actions/warm.gd"),
	"sit": preload("res://simulation/actions/sit.gd"),
	"sleep": preload("res://simulation/actions/sleep.gd"),
	"rest": preload("res://simulation/actions/rest.gd"),
	"butcher": preload("res://simulation/actions/butcher.gd"),
	"hunt": preload("res://simulation/actions/hunt.gd"),
	"fish": preload("res://simulation/actions/fish.gd"),
	"gather": preload("res://simulation/actions/gather.gd"),
	"fuel": preload("res://simulation/actions/fuel.gd"),
	"dry": preload("res://simulation/actions/dry.gd"),
	"flee": preload("res://simulation/actions/flee.gd"),
	"sew": preload("res://simulation/actions/craft.gd"),
	"repair": preload("res://simulation/actions/craft.gd"),
	"make_tool": preload("res://simulation/actions/trap.gd"),
	"set_trap": preload("res://simulation/actions/trap.gd"),
	"check_trap": preload("res://simulation/actions/trap.gd"),
	"forage": preload("res://simulation/actions/forage.gd"),
	"stash": preload("res://simulation/actions/stash.gd"),
	"ask": preload("res://simulation/actions/share.gd"),
	"give": preload("res://simulation/actions/share.gd"),
	"unstash": preload("res://simulation/actions/stash.gd"),
}
