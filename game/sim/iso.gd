class_name Iso
const SKY := 104.0                    ## how high aircraft fly, in pixels
## Grid x runs down-right on the screen and grid y down-left; a tile is 128 x 64.


static func to_screen(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * 64.0, (p.x + p.y) * 32.0)


static func to_grid(s: Vector2) -> Vector2:
	return Vector2(s.y / 64.0 + s.x / 128.0, s.y / 64.0 - s.x / 128.0)


static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


static func center_on_screen(cell: Vector2i) -> Vector2:
	return to_screen(center(cell))
