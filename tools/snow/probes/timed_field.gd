extends "res://scripts/snow_field.gd"
var tw := 0; var tp := 0; var nc := 0
func wheel(car,w,p: Vector2,dt: float) -> float:
	var t := Time.get_ticks_usec(); var r: float = super.wheel(car,w,p,dt); tw += Time.get_ticks_usec()-t; return r
func plough(car,dt: float):
	var t := Time.get_ticks_usec(); super.plough(car,dt); tp += Time.get_ticks_usec()-t
