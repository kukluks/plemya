extends RefCounted
# Способы и вещи, описанные данными. ЗАГОТОВКА: игра пока этим не пользуется.

# Свойства вещей. Дело требует свойство, а не конкретный предмет.
const ITEMS := {
	hands = [],
	stick = ["long"],
	stone = ["heavy"],
	flint = ["sharp", "heavy"],
	spear = ["long", "sharp"],
	cord = ["flexible"],
	hook = ["sharp", "curved"],
	net = ["flexible", "wide"],
}

# Ступени: needs — какие свойства нужны (каждое от какой-нибудь вещи под рукой),
# place — что должно быть рядом. Выше tier — лучше способ.
const WAYS := [
	{id = "fish_hands", task = "fish", tier = 0, needs = [], place = "water"},
	{id = "fish_spear", task = "fish", tier = 1, needs = ["long", "sharp"], place = "water"},
	{id = "fish_line", task = "fish", tier = 2, needs = ["flexible", "curved"], place = "water"},
	{id = "fish_net", task = "fish", tier = 3, needs = ["flexible", "wide"], place = "water"},
]

# Это знают все с самого начала.
const BASIC := ["fish_hands"]

static func has_properties(needs: Array, items: Array) -> bool:
	return needs.all(func(prop: String) -> bool:
		return items.any(func(item: String) -> bool: return (ITEMS.get(item, []) as Array).has(prop)))

# Знает ли, есть ли чем и есть ли где. Умение (навык) влияет на удачу, а не на это.
static func can_use(way: Dictionary, known: Array, items: Array, places: Array) -> bool:
	return known.has(way.id) and places.has(way.place) and has_properties(way.needs, items)
