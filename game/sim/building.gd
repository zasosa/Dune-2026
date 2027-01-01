class_name Building
extends RefCounted

var id := 0
var kind := ""
var side: Side
var def: Dictionary
var cell := Vector2i.ZERO            ## top corner tile
var hp := 0.0
var full := 1.0                      ## health when undamaged
var alive := true
var age := 0.0
var dark := 0.0                      ## seconds a power plant gives nothing
var stopped := 0.0                   ## seconds a factory or barracks stands still
var repairing := false
var reload := 0.0
var target: RefCounted
var door := Vector2i(-1, -1)         ## tile in front of the door where units appear or harvesters unload
var rally := Vector2i(-1, -1)
var visitor: Unit                    ## harvester that owns the door right now
var line: Array[Unit] = []           ## harvesters waiting for the door
var pads: Array = []                 ## aircraft on, or on their way to, each landing pad; null where free
var strips: Array[Rect2] = []        ## outline on the screen
var bounds := Rect2()
var known_by := {}                   ## sides that have seen it; only counts with fog of war
var blocked := {}                    ## unit kind -> tiles this building closes


func max_hp() -> float:
	return full


func rect() -> Rect2i:
	return Rect2i(cell, def.foot)


## Tiles nobody can drive on. New pictures leave the row in front of a gate free.
func solid() -> Rect2i:
	return Art.solid(side.house, kind, cell)


## The spot on a landing pad where an aircraft stands, in tiles.
func pad_at(i: int) -> Vector2:
	return middle() + Iso.to_grid(Art.pads(side.house)[i])


func middle() -> Vector2:
	return Vector2(cell) + Vector2(def.foot) / 2.0


func distance_to(p: Vector2) -> float:
	var r := Rect2(rect())
	return p.distance_to(p.clamp(r.position, r.end))
