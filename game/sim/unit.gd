class_name Unit
extends RefCounted

enum Order { IDLE, MOVE, ATTACK, HUNT, HARVEST }

var id := 0
var kind := ""
var side: Side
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
# harvester
var docking := 0.0                    ## seconds stood still on the way to the refinery's door
var cleared := 0                      ## how often others were sent out of its way
var swallowed := false
var cargo := 0.0
var job := "seek"
var refinery: Building


func max_hp() -> float:
	return def.hp


func moving() -> bool:
	return next != cell


func parked() -> bool:
	return next == cell and path.is_empty()


## Where to draw it between two steps of the rules.
func at() -> Vector2:
	return before.lerp(shown, Engine.get_physics_interpolation_fraction())


func middle() -> Vector2:
	return pos


func distance_to(p: Vector2) -> float:
	return pos.distance_to(p)
