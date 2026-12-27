class_name PortraitRects
extends RefCounted
## Moves a screen's own nodes between their landscape rects (as its scene
## places them) and a table of portrait rects, for each overlay's
## set_portrait(). The landscape rects are read once, the first time.


## Lays `root` and the nodes named in `rects` (path -> Rect2, "." for the root
## itself) out for portrait if `on`, else back where the scene had them.
static func apply(root: Control, rects: Dictionary, on: bool) -> void:
	if not root.has_meta(&"landscape_rects"):
		var saved := {}
		for path: String in rects:
			var c := _node(root, path)
			saved[path] = Rect2(c.position, c.size)
		root.set_meta(&"landscape_rects", saved)
	var land: Dictionary = root.get_meta(&"landscape_rects")
	for path: String in land:
		var r: Rect2 = rects[path] if on else land[path]
		var c := _node(root, path)
		c.position = r.position
		c.size = r.size


static func _node(root: Control, path: String) -> Control:
	return root if path == "." else root.get_node(path) as Control
