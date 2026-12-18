extends RefCounted

const HEADER := "GDS1"
const HASH_SIZE := 32


static func _checksum(payload: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(payload)
	return hash.finish()


static func write(path: String, data: Dictionary) -> Error:
	var payload := var_to_bytes(data)
	if payload.is_empty():
		return ERR_INVALID_DATA
	var pending := path + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(HEADER.to_ascii_buffer())
	file.store_buffer(_checksum(payload))
	file.store_buffer(payload)
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return result
	# A crash between renames leaves the previous complete save in .bak.
	var backup := path + ".bak"
	if FileAccess.file_exists(path):
		result = DirAccess.rename_absolute(path, backup)
		if result != OK:
			return result
	result = DirAccess.rename_absolute(pending, path)
	if result != OK and FileAccess.file_exists(backup):
		var recovery := DirAccess.rename_absolute(backup, path)
		if recovery != OK:
			push_error("恢复存档失败，上一份完整存档位于 %s" % backup)
	return result


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		path += ".bak"
		push_warning("上次保存中断，正在读取备份 %s" % path)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("无法打开存档 %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	if file.get_length() <= HEADER.length() + HASH_SIZE or file.get_buffer(HEADER.length()) != HEADER.to_ascii_buffer():
		push_error("存档头无效 %s" % path)
		return {}
	var digest := file.get_buffer(HASH_SIZE)
	var payload := file.get_buffer(file.get_length() - file.get_position())
	if payload.is_empty() or digest != _checksum(payload):
		push_error("存档校验失败 %s" % path)
		return {}
	var data: Variant = bytes_to_var(payload)
	if not data is Dictionary or data.is_empty():
		push_error("存档内容无效 %s" % path)
		return {}
	return data
