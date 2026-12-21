extends StaticBody3D

@rpc("authority", "call_local", "reliable") func exploded(by_who):
	get_node("../../score").increase_score(by_who)
	$anim.play("explode")
