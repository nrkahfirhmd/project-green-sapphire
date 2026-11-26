extends Control
## Home (handoff screen 01): a captioned, framed title with a row of five
## diamonds, then PLAY and SETTINGS. Settings opens the shared settings
## panel (screen 02) over it. Built in code from the UI kit so it matches
## every other screen.

const UI := preload("res://scripts/ui/ui.gd")
const W := preload("res://scripts/ui/ui_widgets.gd")
const Btn := preload("res://scripts/ui/ui_button.gd")
const Settings := preload("res://scripts/ui/settings_panel.gd")
const JAIL := "res://scenes/hub.tscn"
const PROLOGUE := "res://scenes/prologue.tscn"
const Backdrop := preload("res://scripts/title_backdrop.gd")

var _menu: Control
var _play: BaseButton
var _settings: Control
var _iron: Control
var _gems: Control
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.ambience("home")
	Music.play("title")

	# the jail at night, through the same dither pass as the game; the menu
	# goes on top of the pass, so it stays crisp
	add_child(Backdrop.new())
	var dither := ColorRect.new()
	dither.name = "Dither"
	dither.add_to_group("dither")
	dither.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dither.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dither.material = ShaderMaterial.new()
	dither.material.shader = preload("res://shaders/dither.gdshader")
	add_child(dither)

	var col := W.vbox(28)
	# caption flanked by two lines
	var cap := W.hbox(24, BoxContainer.ALIGNMENT_CENTER)
	cap.add_child(W.Shape.new(Vector2(120, 26), _line))
	cap.add_child(W.Text.new("PRISONER OF THE MIND", 24, 600, 0.4, UI.CORE))
	cap.add_child(W.Shape.new(Vector2(120, 26), _line))
	col.add_child(cap)
	# framed title
	var title := W.Frame.new(28, 64)
	title.fill = Color(0, 0, 0, 0)
	title.add_child(W.Text.new("GREEN SAPPHIRE", 112, 600, 0.2, UI.JADE))
	var tc := CenterContainer.new()
	tc.add_child(title)
	col.add_child(tc)
	# five diamonds: outlines, the middle one solid and larger. A glow runs
	# along the row every few seconds and the middle one breathes.
	_gems = W.Shape.new(Vector2(0, 36), func(c: Control, s: Vector2):
		var wave := fmod(_t, 3.2) / 0.9           # passes the five in 0.9 s, then rests
		for i in 5:
			var p := Vector2(s.x * 0.5 + (i - 2) * 52.0, s.y * 0.5)
			var lit := maxf(0.0, 1.0 - absf(wave * 5.0 - i - 0.5))
			if i == 2:
				UI.diamond(c, p, 28.0 * (1.0 + 0.06 * sin(_t * 2.2) + 0.12 * lit), UI.CORE)
			else:
				UI.diamond(c, p, 18.0 * (1.0 + 0.15 * lit), UI.CORE, false)
				if lit > 0.0:
					UI.diamond(c, p, 18.0 * (1.0 + 0.15 * lit), Color(UI.CORE, lit * 0.8)))
	col.add_child(_gems)

	var buttons := W.vbox(16)
	buttons.add_theme_constant_override("separation", 12)
	_play = Btn.new("PLAY", Vector2(400, 84), 32)
	var iron := Btn.new("IRON RUN", Vector2(400, 84), 32)
	var settings := Btn.new("SETTINGS", Vector2(400, 84), 32)
	buttons.add_child(_play)
	if not Game.runs.is_empty():   # unlocked by finishing a first run
		buttons.add_child(iron)
	else:
		iron.queue_free()
	buttons.add_child(settings)
	var bc := CenterContainer.new()
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_top", 24)
	bm.add_child(buttons)
	bc.add_child(bm)
	if not Game.runs.is_empty():
		var bcc := CenterContainer.new()
		bcc.add_child(W.Text.new("FASTEST RUN  " + UI.fmt_time(float(Game.runs[0]["time"])), 20, 400, 0.2))
		col.add_child(bcc)
	col.add_child(bc)

	_menu = W.top_centred(col, 150)
	add_child(_menu)

	_settings = Settings.new()
	_settings.hide()
	add_child(_settings)

	_play.pressed.connect(func():
		if Game.iron:          # leaving an iron run for a normal one starts afresh
			Game.iron = false
			Game.new_game()
		Game.go(JAIL if Game.prologue_done else PROLOGUE))
	iron.pressed.connect(_open_iron.bind(true))
	settings.pressed.connect(_open_settings.bind(true))
	_settings.closed.connect(_open_settings.bind(false))
	_play.grab_focus.call_deferred()

	# rows arrive one after another, each rising 16 units as it fades in
	var i := 0
	for row in col.get_children():
		row.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.1 + 0.09 * i)
		tw.tween_property(row, "modulate:a", 1.0, 0.3).set_ease(Tween.EASE_OUT)
		i += 1
	if not Game.reduced_motion:
		_menu.offset_top += 16.0
		create_tween().tween_property(_menu, "offset_top", _menu.offset_top - 16.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _process(delta: float) -> void:
	_t += delta
	_gems.queue_redraw()


## The iron picker: ten modifiers in two columns, each one on a level of
## iron. Permadeath is what makes a run iron, so it can't be switched off.
func _open_iron(on: bool) -> void:
	if _iron == null:
		var col := W.vbox(28)
		var level := W.Text.new("", 40, 600, 0.15)
		var lc := CenterContainer.new()
		lc.add_child(level)
		col.add_child(lc)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 12)
		var show_level := func(): level.set_text("IRON  %d / %d" % [Game.iron_mods.size(), Game.IRON_MODS.size()])
		for m in Game.IRON_MODS:
			var b := Btn.new(m[1], Vector2(460, 76), 24)
			b.segment = true
			b.active = Game.iron_mods.has(m[0])
			b.pressed.connect(func():
				if m[0] == "permadeath":
					return
				b.active = not b.active
				if b.active:
					Game.iron_mods.append(m[0])
				else:
					Game.iron_mods.erase(m[0])
				b.queue_redraw()
				show_level.call())
			grid.add_child(b)
		show_level.call()
		col.add_child(grid)
		var row := W.hbox(16, BoxContainer.ALIGNMENT_CENTER)
		var start := Btn.new("START", Vector2(460, 92), 32)
		var back := Btn.new("BACK", Vector2(300, 92), 28)
		row.add_child(start)
		row.add_child(back)
		col.add_child(row)
		# permadeath: a fresh run, and a defeat anywhere loses every sapphire
		start.pressed.connect(func():
			Game.change("iron_mods", Game.iron_mods)      # saved for next time
			Game.new_game()
			Game.iron = true
			Game.go(JAIL if Game.prologue_done else PROLOGUE))
		back.pressed.connect(_open_iron.bind(false))
		_iron = W.top_centred(col, 90)
		add_child(_iron)
	_iron.visible = on
	_menu.visible = not on
	var shown: Control = _iron if on else _menu
	shown.modulate.a = 0.0
	create_tween().tween_property(shown, "modulate:a", 1.0, 0.15).set_ease(Tween.EASE_OUT)
	if on:
		_iron.find_children("*", "BaseButton", true, false)[0].grab_focus.call_deferred()
	else:
		_play.grab_focus.call_deferred()


func _open_settings(on: bool) -> void:
	_menu.visible = not on
	var shown: Control = _settings if on else _menu
	shown.modulate.a = 0.0
	create_tween().tween_property(shown, "modulate:a", 1.0, 0.15).set_ease(Tween.EASE_OUT)
	if on:
		_settings.open()
	else:
		_settings.hide()
		_play.grab_focus()


func _line(c: Control, s: Vector2) -> void:
	c.draw_rect(Rect2(0, s.y * 0.5 - 1.0, s.x, 2.0), UI.CORE)

