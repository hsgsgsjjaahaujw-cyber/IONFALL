class_name ShopPanel
extends Control
## MX1 shop + daily gift overlay: Shadat balance, the 7-day login gift
## (claim once a day) and the outfit suits (Outfits.CATALOG) as coloured
## cards. Buying/wearing saves through Profile; no real-money anything.

signal closed

var _coins: Label
var _daily_row: HBoxContainer
var _claim: Button
var _grid: GridContainer
var _note: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(UiStyle.BG, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	root.add_child(head)
	var title := UiStyle.label("SHOP_TITLE", &"HeaderLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_coins = UiStyle.label("", &"HeaderLabel", HORIZONTAL_ALIGNMENT_RIGHT)
	_coins.add_theme_color_override("font_color", UiStyle.ACCENT)
	head.add_child(_coins)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 14)
	scroll.add_child(column)

	# Daily gift card: seven day chips + claim.
	var gift := PanelContainer.new()
	gift.theme_type_variation = &"CardPanel"
	column.add_child(gift)
	var gift_box := VBoxContainer.new()
	gift_box.add_theme_constant_override("separation", 10)
	gift.add_child(gift_box)
	gift_box.add_child(UiStyle.label("SHOP_DAILY_TITLE", &"HeaderLabel"))
	gift_box.add_child(UiStyle.label("SHOP_DAILY_SUB", &"DimLabel"))
	_daily_row = HBoxContainer.new()
	_daily_row.add_theme_constant_override("separation", 8)
	gift_box.add_child(_daily_row)
	_claim = UiStyle.menu_button("SHOP_CLAIM", &"PrimaryButton")
	_claim.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_claim.custom_minimum_size = Vector2(280, 56)
	_claim.pressed.connect(_on_claim)
	gift_box.add_child(_claim)

	# Generated legendary-skins banner over the outfit cards.
	column.add_child(Art.banner("res://ui/art/banner_skins.b64", 170))
	column.add_child(UiStyle.label("SHOP_OUTFITS_TITLE", &"HeaderLabel"))
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	column.add_child(_grid)
	_note = UiStyle.label("", &"DimLabel")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	column.add_child(_note)

	var back := UiStyle.menu_button("MENU_BACK", &"PrimaryButton")
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.custom_minimum_size.x = 240
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(close)
	root.add_child(back)
	visible = false


func open() -> void:
	_refresh()
	visible = true
	_claim.grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _on_claim() -> void:
	var paid := Profile.claim_daily()
	_note.text = tr("SHOP_CLAIMED") % paid if paid > 0 else tr("SHOP_CLAIMED_ALREADY")
	_refresh()


func _refresh() -> void:
	_coins.text = (tr("SHOP_COINS") % Profile.data.coins()) + " · " \
			+ (tr("SHOP_GEMS") % Profile.data.gems())
	var today := Time.get_date_string_from_system()
	var claim_day := Profile.data.daily_claim_day(today)
	var streak := int(Profile.data.data.daily.streak)
	for c in _daily_row.get_children():
		c.queue_free()
	for i in ProfileData.DAILY_REWARDS.size():
		var day := i + 1
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var done := claim_day == 0 and day <= streak or claim_day > 0 and day < claim_day
		var next := day == claim_day
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiStyle.ACCENT, 0.85) if next else \
				Color(UiStyle.GOOD, 0.35) if done else Color(0.02, 0.04, 0.07, 0.55)
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(2 if next else 1)
		sb.border_color = UiStyle.ACCENT if next else UiStyle.LINE
		sb.set_content_margin_all(10)
		chip.add_theme_stylebox_override("panel", sb)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		chip.add_child(box)
		var d := UiStyle.label(tr("SHOP_DAY") % day, &"DimLabel", HORIZONTAL_ALIGNMENT_CENTER)
		if next:
			d.add_theme_color_override("font_color", UiStyle.BG)
		box.add_child(d)
		var amount := UiStyle.label(str(ProfileData.DAILY_REWARDS[i]), &"HeaderLabel",
				HORIZONTAL_ALIGNMENT_CENTER)
		if next:
			amount.add_theme_color_override("font_color", UiStyle.BG)
		box.add_child(amount)
		_daily_row.add_child(chip)
	_claim.disabled = claim_day == 0
	_claim.text = tr("SHOP_CLAIM") % ProfileData.DAILY_REWARDS[claim_day - 1] \
			if claim_day > 0 else tr("SHOP_CLAIMED_ALREADY")
	_refresh_outfits()


func _refresh_outfits() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var selected := Profile.data.selected_outfit()
	for o: Dictionary in Outfits.CATALOG:
		_grid.add_child(_outfit_card(o, selected))


## A suit card: two-tone colour block (main + accent stripe), name, and a
## buy/wear/wearing button.
func _outfit_card(o: Dictionary, selected: String) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	# The suit's accent colours the card's edge, so violet/gold/red suits
	# read as premium at a glance.
	card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.PANEL_LIGHT, o.accent, 16))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var swatch := HBoxContainer.new()
	swatch.custom_minimum_size.y = 72
	swatch.add_theme_constant_override("separation", 0)
	box.add_child(swatch)
	var main := ColorRect.new()
	main.color = o.main
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_stretch_ratio = 3.0
	swatch.add_child(main)
	var accent := ColorRect.new()
	accent.color = o.accent
	accent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swatch.add_child(accent)
	box.add_child(UiStyle.label(o.name, &"HeaderLabel", HORIZONTAL_ALIGNMENT_CENTER))
	# Every suit shows its rarity (common included), in the rarity colour.
	var rarity_label := UiStyle.label(Outfits.rarity_key(o), &"DimLabel",
			HORIZONTAL_ALIGNMENT_CENTER)
	rarity_label.add_theme_color_override("font_color", Outfits.rarity_color(o))
	box.add_child(rarity_label)
	var owned := Profile.data.owns_outfit(o.id)
	var wearing: bool = selected == o.id
	var price := int(o.price)
	var gem_price := int(o.get("gems", 0))
	var b := UiStyle.menu_button("", &"PrimaryButton" if wearing else &"GhostButton")
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y = 50
	if wearing:
		b.text = tr("SHOP_WEARING")
		b.disabled = true
	elif owned:
		b.text = tr("SHOP_WEAR")
	elif Wardrobe.TRIAL_UNLOCK_ALL:
		# Trial: everything wearable now; the price stays shown.
		b.text = tr("SHOP_WEAR_TRIAL") % (tr("SHOP_PRICE_GEMS") % gem_price if gem_price > 0
				else tr("SHOP_PRICE_COINS") % price)
	elif gem_price > 0:
		b.text = tr("SHOP_BUY_GEMS") % gem_price
		b.disabled = Profile.data.gems() < gem_price
	elif price == 0:
		b.text = tr("SHOP_FREE")
	else:
		b.text = tr("SHOP_BUY") % price
		b.disabled = Profile.data.coins() < price
	b.pressed.connect(func() -> void:
		if Outfits.wear(o.id):
			_note.text = tr("SHOP_WORE") % tr(o.name)
		elif gem_price > 0:
			_note.text = tr("SHOP_NOT_ENOUGH_GEMS")
		else:
			_note.text = tr("SHOP_NOT_ENOUGH")
		_refresh())
	box.add_child(b)
	return card


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
