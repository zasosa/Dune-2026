class_name Unit
extends RefCounted

enum Order { IDLE, MOVE, ATTACK, HUNT, HARVEST }

var id := 0
var kind := ""
var side: Side                       ## whom it obeys
var owner: Side                      ## who built it; differs from side while it is under gas
var gassed := 0.0                    ## seconds until it returns to its owner
var immune := 0.0                    ## seconds in which gas does nothing
var fuse := 0.0                      ## seconds a saboteur has been setting the charge
var planted := 0.0                   ## seconds a thumper goes on beating
var seen_by := {}                    ## sides that have someone close enough to see a hidden soldier
var def: Dictionary
var pos := Vector2.ZERO              ## where it stands, in tiles
var shown := Vector2.ZERO            ## where it is drawn: follows pos a moment later, which rounds off corners
var before := Vector2.ZERO           ## the same one step earlier
var speed := 0.0                     ## tiles per second right now
var over := 0.0                      ## way left over from the step that reached a tile
var jam := -1                        ## is the tile after the next one taken? -1 not looked yet
var cell := Vector2i.ZERO
var next := Vector2i.ZERO            ## tile it is driving to; same as cell when standing
var claim := Rect2()                 ## screen area nobody else may enter
var path: Array[Vector2i] = []
var goal := Vector2i.ZERO:
	set(to):
		goal = to
		wish = to
var wish := Vector2i.ZERO              ## where it was sent; a crowd there may move the goal, but never away from this
var order := Order.IDLE
var hp := 0.0
var alive := true
var facing := PI / 4.0               ## ground angle of the hull
var aim := PI / 4.0                  ## ground angle of the gun
var walked := 0.0
var reload := 0.0
var fired := 9.0                     ## seconds since the last shot
var target: RefCounted
var hunt_goal := Vector2i.ZERO
var stuck := 0.0
var patience := 0.4
var tries := 0
var hold := 0.0                      ## stays aside this long before driving on
var fuss := 0                        ## how often it was held up since the last order
var think := 0.0
var slowed := 0.0                     ## seconds a poisoned dart still slows it
var slow_by := 0.0                    ## share of its speed it loses meanwhile
# heroes
var wait := 0.0                       ## seconds until the power can be used again
var door_wait := 0.0                  ## the same for entering buildings
var quiet := 99.0                     ## seconds since it last fought
var plan := {}                        ## power or building it is walking to: {what} or {enter}
var plan_think := 0.0
var shield := 0.0                     ## seconds the shield stays up
var leap := {}                        ## while in the air: from, to, age, prey
var guise := {}                       ## whom it looks like: side, kind
var hideout: Building                 ## building it is in
var inside := 0.0                     ## seconds left in there
# harvester
var lift: Unit                        ## the carryall that comes for it
var held := false                     ## stands still so that the carryall can take it
var carried := false                  ## hangs under a carryall and is nowhere on the ground
var docking := 0.0                    ## seconds stood still on the way to the refinery's door
var cleared := 0                      ## how often others were sent out of its way
var swallowed := false
var cargo := 0.0
var job := "seek"
var refinery: Building


func max_hp() -> float:
	return def.hp


## What its enemies' weapons have to get through.
func armor() -> String:
	return def.armor


func moving() -> bool:
	return next != cell


func armed() -> bool:
	return def.weapon != ""


func trait_of(what: String, without: float) -> float:
	return def.traits.get(what, without)


## Hidden from everyone who is not close, until it fires.
func hides() -> bool:
	return def.traits.has("hidden_beyond") and fired > def.traits.revealed_seconds


func parked() -> bool:
	return next == cell and path.is_empty()


## Where to draw it between two steps of the rules.
func at() -> Vector2:
	return before.lerp(shown, Engine.get_physics_interpolation_fraction())


func middle() -> Vector2:
	return pos


func distance_to(p: Vector2) -> float:
	return pos.distance_to(p)
