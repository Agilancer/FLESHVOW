extends SceneTree
## Builds a labelled-by-order contact sheet of every *_c.webp texture: godot --headless --script res://tools/contact_sheet.gd -- <out.png>


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var names: Array[String] = []
	for f in DirAccess.get_files_at("res://assets/bm/tex"):
		if f.ends_with("_c.webp"):
			names.append(f)
	names.sort()
	var cols := 8
	var cell := 128
	var rows := ceili(names.size() / float(cols))
	var sheet := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(1, 0, 1))
	for i in names.size():
		var tex: Texture2D = load("res://assets/bm/tex/" + names[i])
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(cell - 4, cell - 4)
		sheet.blit_rect(img, Rect2i(0, 0, cell - 4, cell - 4), Vector2i((i % cols) * cell + 2, (i / cols) * cell + 2))
		print(i, " ", names[i], " alpha=", img.detect_alpha())
	sheet.save_png(out)
	quit()
