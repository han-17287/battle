extends RefCounted

static func save(viewport: Viewport, prefix: String, directory := "user://screenshots") -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var path := ProjectSettings.globalize_path(directory)
	if DirAccess.make_dir_recursive_absolute(path) != OK and not DirAccess.dir_exists_absolute(path):
		return ""
	await RenderingServer.frame_post_draw
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var output := path.path_join("%s-%s-%03d.png" % [prefix, stamp, Time.get_ticks_msec() % 1000])
	var picture := viewport.get_texture().get_image()
	if picture == null or picture.is_empty() or picture.save_png(output) != OK:
		return ""
	return output
