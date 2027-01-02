class_name ExactNumbers extends RefCounted
# Точная запись дробных чисел в сохранение.
# JSON в Godot теряет последние биты чисел, поэтому float64 кодируется
# компактной hex-строкой "f64:<16 hex>" (8 байт IEEE-754) без потерь.
# Старые форматы var_to_bytes (PackedByteArray / массив байт / "[3, 0, ...]")
# по-прежнему читаются для совместимости.

const HEX_PREFIX := "f64:"
const HEX_LENGTH := 20   # "f64:" + 16 hex-символов

static func encode(value: float) -> String:
	var arr := PackedFloat64Array()
	arr.append(value)
	return HEX_PREFIX + arr.to_byte_array().hex_encode()

static func is_hex_encoded(value: Variant) -> bool:
	if not value is String:
		return false
	var text := String(value)
	if text.length() != HEX_LENGTH or not text.begins_with(HEX_PREFIX):
		return false
	for i in range(4, HEX_LENGTH):
		var c := text.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 70) or (c >= 97 and c <= 102)):
			return false
	return true

static func decode(value: Variant, fallback: float = 0.0) -> float:
	if value is String:
		var text := String(value)
		if is_hex_encoded(text):
			var hex_bytes := text.substr(4).hex_decode()
			if hex_bytes.size() == 8:
				return hex_bytes.to_float64_array()[0]
			return fallback
		if text.begins_with("["):
			# Старый JSON превратил байты в строку "[3, 0, ...]": читаем числа обратно.
			var packed := PackedByteArray()
			for part in text.trim_prefix("[").trim_suffix("]").split(","):
				var trimmed := part.strip_edges()
				if trimmed != "":
					packed.append(int(trimmed))
			return _from_packed(packed, fallback)
		return text.to_float()
	if value is PackedByteArray:
		return _from_packed(value, fallback)
	if value is Array:
		var packed := PackedByteArray()
		for byte in value:
			packed.append(int(byte))
		return _from_packed(packed, fallback)
	if value == null:
		return fallback
	return float(value)

static func _from_packed(packed: PackedByteArray, fallback: float) -> float:
	if packed.is_empty():
		return fallback
	var decoded: Variant = bytes_to_var(packed)
	return float(decoded) if decoded != null else fallback
