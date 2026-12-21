extends HBoxContainer

var player_labels = {}

func _process(delta):
	var rocks_left = get_node("../rocks").get_child_count()
	if (rocks_left == 0):
		var winner_name = ""
		var winner_score = 0
		for p in player_labels:
			if (player_labels[p].score > winner_score):
				winner_score = player_labels[p].score
				winner_name = player_labels[p].name

		get_node("../winner").set_text("THE WINNER IS:\n" + winner_name)
		get_node("../winner").show()

func increase_score(for_who):
	assert(for_who in player_labels)
	var pl = player_labels[for_who]
	pl.score += 1
	pl.label.set_text(pl.name + "\n" + str(pl.score))

func add_player(id, new_player_name):
	var l = Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_text(new_player_name + "\n" + "0")
	l.set_h_size_flags(SIZE_EXPAND_FILL)
	var font = preload("res://montserrat.otf")
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_font_override("font", font)
	add_child(l)

	player_labels[id] = { name = new_player_name, label = l, score = 0 }

func _ready():
	get_node("../winner").hide()
	set_process(true)

func _on_exit_game_pressed():
	gamestate.end_game()


func _on_Quit_pressed():
	_on_exit_game_pressed()
