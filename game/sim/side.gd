class_name Side
extends RefCounted
## One player: money, power and what is being made.

var index := 0
var house := "t"
var human := false
var roomy := false                      ## a computer player that found no room: longer roads to its doors are fine too
var beaten := false
var level := 1                        ## of the Construction Yard, 1 to 3. It is kept whatever is destroyed.
var credits := 0.0
var hero_back := 0.0                  ## time at which a new hero may be trained
var radar_off := 0.0                  ## seconds without a radar map
var made := 0
var used := 0
var speed := 1.0                      ## production speed, set by the difficulty for the computer
var income := 1.0
## Lines of work. Each entry: {kind, paid, progress, ready}
var lines := {"yard": [], "barracks": [], "works": [], "airfield": []}
var stats := {built = 0, lost = 0, killed = 0, mined = 0}


func low_power() -> bool:
	return used > made


func line_of(kind: String) -> String:
	return "yard" if Catalog.by_yard(kind) else Catalog.info(kind, house).from


func count(kind: String) -> int:
	return lines[line_of(kind)].filter(func(j): return j.kind == kind).size()
