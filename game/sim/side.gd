class_name Side
extends RefCounted
## One player: money, power and what is being made.

var index := 0
var house := "t"
var human := false
var beaten := false
var upgraded := false                 ## the yard can lay 3x3 concrete
var credits := 0.0
var made := 0
var used := 0
var speed := 1.0                      ## production speed, set by the difficulty for the computer
var income := 1.0
## Lines of work. Each entry: {kind, paid, progress, ready}
var lines := {"yard": [], "barracks": [], "works": []}
var stats := {built = 0, lost = 0, killed = 0, mined = 0}


func low_power() -> bool:
	return used > made


func line_of(kind: String) -> String:
	return "yard" if Catalog.by_yard(kind) else Catalog.info(kind, house).from


func count(kind: String) -> int:
	return lines[line_of(kind)].filter(func(j): return j.kind == kind).size()
