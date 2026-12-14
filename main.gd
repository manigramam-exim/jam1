extends Control

@onready var money_label: Label = %MoneyLabel
@onready var discs_label: Label = %DiscsLabel
@onready var day_timer_label: Label = %DayTimerLabel
@onready var order_list: VBoxContainer = %OrderList
@onready var collection_grid: GridContainer = %CollectionGrid
@onready var burner_box: VBoxContainer = %BurnerBox

#added for burner scene
@onready var burner_slot_1:PanelContainer = %BurnerSlot1
@onready var selected_label:Label = %SelectedLabel
@onready var ready_label:Label = %ReadyLabel

#added for day clock and shop (stage 3)
@onready var day_label: Label = %DayLabel
@onready var day_timer: Timer = %DayTimer
@onready var order_spawn_timer: Timer = %OrderSpawnTimer
@onready var shop_overlay: CenterContainer = %ShopOverlay
@onready var shop_money_label: Label = %ShopMoneyLabel
@onready var shop_items: VBoxContainer = %ShopItems
@onready var next_day_btn: Button = %NextDayBtn

#added for start screen and endings (stage 4a)
@onready var background: ColorRect = %Background
@onready var start_overlay: CenterContainer = %StartOverlay
@onready var start_text: Label = %StartText
@onready var start_btn: Button = %StartBtn
@onready var end_overlay: CenterContainer = %EndOverlay
@onready var end_title: Label = %EndTitle
@onready var end_stats: Label = %EndStats
@onready var restart_btn: Button = %RestartBtn

#added for pop-up ads (stage 4b)
@onready var popup_timer: Timer = %PopupTimer
@onready var popup_ad: PanelContainer = %PopupAd
@onready var ad_shield: Control = %AdShield
@onready var ad_body: Label = %AdBody
@onready var close_ad_btn: Button = %CloseAdBtn
@onready var sfx_click: AudioStreamPlayer = %SfxClick

#added for the dial-up loading screen
@onready var loading_overlay: CenterContainer = %LoadingOverlay
@onready var loading_label: Label = %LoadingLabel
@onready var loading_bar: ProgressBar = %LoadingBar
@onready var sfx_dialup: AudioStreamPlayer = %SfxDialup
@onready var bg_music: AudioStreamPlayer = %BgMusic
@onready var sfx_popup: AudioStreamPlayer = %SfxPopup
@onready var sfx_win: AudioStreamPlayer = %SfxWin
@onready var hint_label: Label = %HintLabel

# static: survives "REBOOT SYSTEM", so we only dial in once per launch
static var has_connected: bool = false
# true once the Day 1 lessons are finished, so a reboot skips them
static var tutorial_done: bool = false

# --- DAY 1 TUTORIAL ---
enum Lesson { NONE, PICK_SAFE, BURN_SAFE, WAIT_SAFE, SHIP_SAFE,
	PICK_FAST, BURN_FAST, WAIT_FAST, STABILIZE, FINISH_FAST, SHIP_FAST, AD }
const SAFE_LESSON_ID: String = "scifi_dvd"
const FAST_LESSON_ID: String = "techno_cd"
const LESSON_TEXT: Dictionary = {
	Lesson.PICK_SAFE: ">> 1/7  A customer wants a disc. Pick that title.",
	Lesson.BURN_SAFE: ">> 2/7  Burn it at 2x, the safe speed.",
	Lesson.WAIT_SAFE: ">> 2/7  2x is slow, so your PC keeps the BUFFER full. No STABILIZE needed.",
	Lesson.SHIP_SAFE: ">> 3/7  Disc ready. Press SHIP on the order to get paid.",
	Lesson.PICK_FAST: ">> 4/7  Another order. Pick its title.",
	Lesson.BURN_FAST: ">> 4/7  Now burn at 8x. It is faster, but watch the BUFFER.",
	Lesson.WAIT_FAST: ">> 4/7  8x writes faster than your PC can feed it. The BUFFER is draining!",
	Lesson.STABILIZE: ">> 5/7  An empty BUFFER ruins the disc. Click STABILIZE to refill it.",
	Lesson.FINISH_FAST: ">> 5/7  Saved! The BUFFER is full again.",
	Lesson.SHIP_FAST: ">> 6/7  SHIP it. 8x earns sooner, if you catch the warning in time.",
	Lesson.AD: ">> 7/7  A pop-up! Close it with [X].",
}
const TUTORIAL_AD: String = "THIS IS A POP-UP AD.\nIt blocks everything until you click [X].\nThe end of day shop sells a blocker."

var lesson: Lesson = Lesson.NONE

var ready_discs:Dictionary = {}



const ORDER_CARD_SCENE:= preload("res://order_card.tscn")
const  MAX_ORDERS:int = 3
const MAX_DAYS: int = 5
const DAY_LENGTH_SEC: int = 60
const BLANK_PACK_COST: int = 15
const MUSIC_START_SEC: float = 21.0  # skip the intro of the track
const AD_BLOCKER_COST: int = 40
const AD_MESSAGES: Array[String] = [
	"CONGRATS! YOU ARE THE\n1,000,000th VISITOR!\nCLICK [X] TO CONTINUE",
	"FREE 56K MODEM UPGRADE!\nNO CREDIT CARD NEEDED!",
	"HOT SINGLE FLOPPY DISCS\nIN YOUR AREA CODE!"
]
const TARGET_MONEY: int = 400  # domain renewal fee: tune this after playtesting


const CATALOG: Dictionary = {
	"scifi_dvd": {
		"title": "Shankar-ish VFX Masala (VCD)",
		"type": "MOVIE",
		"sell_price": 12,
		"unlock_cost": 0
	},
	"techno_cd": {
		"title": "90s Rahman Synth Mix (CD)",
		"type": "MUSIC",
		"sell_price": 10,
		"unlock_cost": 0
	},
	"action_dvd": {
		"title": "Action King Collection Vol 1 (DVD)",
		"type": "MOVIE",
		"sell_price": 18,
		"unlock_cost": 35
	},
	"punk_cd": {
		"title": "Madras Gaana Hits Vol. 2 (CD)",
		"type": "MUSIC",
		"sell_price": 16,
		"unlock_cost": 30
	}
}

var money: int = 40
var blank_discs: int = 10
var owned_ids: Array[String] = ["scifi_dvd", "techno_cd"]
var selected_item_id: String = ""
var day: int = 1
var day_seconds_left: int = DAY_LENGTH_SEC
var orders_shipped_total: int = 0
var normal_background: Color
var has_ad_blocker: bool = false


func _ready() -> void:
	bg_music.stream.loop = true
	bg_music.stream.loop_offset = MUSIC_START_SEC  # each repeat restarts here too
	# every button clicks, including ones created later (cards, shop)
	get_tree().node_added.connect(_hook_click_sound)
	for button in find_children("*", "BaseButton", true, false):
		_hook_click_sound(button)
	refresh_top_bar()
	refresh_collection()
	burner_slot_1.burn_requested.connect(_on_burn_requested)
	burner_slot_1.burn_finished.connect(_on_burn_finished)
	burner_slot_1.burn_failed.connect(_on_burn_failed)
	burner_slot_1.buffer_warning.connect(_on_buffer_warning)
	burner_slot_1.stabilized.connect(_on_stabilized)
	day_timer.timeout.connect(_on_day_timer_timeout)
	next_day_btn.pressed.connect(_start_next_day)
	start_btn.pressed.connect(_on_start_pressed)
	restart_btn.pressed.connect(func(): get_tree().reload_current_scene())
	popup_timer.timeout.connect(_on_popup_timer_timeout)
	close_ad_btn.pressed.connect(_on_close_ad_pressed)
	# while an ad is up, an invisible full-screen shield swallows every other click
	popup_ad.visibility_changed.connect(_on_popup_visibility_changed)
	normal_background = background.color
	hint_label.visible = false
	show_start_screen()


func _hook_click_sound(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(func(): sfx_click.play())


func refresh_top_bar() -> void:
	day_label.text = "[Day: %d/%d]" % [day, MAX_DAYS]
	money_label.text = "[$%d / $%d]" % [money, TARGET_MONEY]
	discs_label.text = "[Discs: %d]" % blank_discs
	day_timer_label.text = "[Mail: %ds]" % day_seconds_left


func refresh_collection() -> void:
	for child in collection_grid.get_children():
		child.queue_free()
	for item_id in owned_ids:
		var item: Dictionary = CATALOG[item_id]
		var btn:= Button.new()
		btn.text = "[%s]\n%s\n($%d)" % [item["type"], item["title"], item["sell_price"]]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_collection_pressed.bind(item_id))
		# during a lesson only the wanted title can be picked
		btn.disabled = lesson != Lesson.NONE and item_id != _lesson_item()
		collection_grid.add_child(btn)
	
func _on_collection_pressed(item_id: String) -> void:
	selected_item_id = item_id
	selected_label.text = "Selected Master: %s" % CATALOG[item_id]["title"]
	if lesson == Lesson.PICK_SAFE:
		set_lesson(Lesson.BURN_SAFE)
	elif lesson == Lesson.PICK_FAST:
		set_lesson(Lesson.BURN_FAST)

func _on_burn_requested(slot:PanelContainer, is_fast:bool) -> void:
	if selected_item_id == "":
		selected_label.text = "Pick a title to burn"
		return
	if blank_discs <= 0:
		selected_label.text = "Out of blank discs"
		flash_screen()
		return
	blank_discs -= 1
	refresh_top_bar()
	slot.start_burn(selected_item_id,CATALOG[selected_item_id]["title"],is_fast)
	if lesson == Lesson.BURN_SAFE:
		set_lesson(Lesson.WAIT_SAFE)
	elif lesson == Lesson.BURN_FAST:
		set_lesson(Lesson.WAIT_FAST)
	
func _on_burn_finished(item_id:String) -> void:
	ready_discs[item_id] = ready_discs.get(item_id,0) + 1
	refresh_ready_label()
	if lesson == Lesson.WAIT_SAFE:
		set_lesson(Lesson.SHIP_SAFE)
	elif lesson == Lesson.FINISH_FAST:
		set_lesson(Lesson.SHIP_FAST)

func _on_burn_failed() -> void:
	selected_label.text = "Burn failed: disc ruined"
	flash_screen()
	check_bankrupt()
	

# --- DAY 1 TUTORIAL ---
# Clock, new orders, patience and random ads all wait until the lessons end.
func start_tutorial() -> void:
	burner_slot_1.hold_warning = true
	spawn_order(SAFE_LESSON_ID)
	set_lesson(Lesson.PICK_SAFE)


# Change the step, then make the screen match it.
func set_lesson(next: Lesson) -> void:
	lesson = next
	hint_label.visible = lesson != Lesson.NONE
	hint_label.text = LESSON_TEXT.get(lesson, "")
	refresh_collection()
	var free_play := lesson == Lesson.NONE
	burner_slot_1.set_speed_locks(
		free_play or lesson == Lesson.BURN_SAFE,
		free_play or lesson == Lesson.BURN_FAST)
	var can_ship := free_play or lesson == Lesson.SHIP_SAFE or lesson == Lesson.SHIP_FAST
	for card in order_list.get_children():
		card.ship_button.disabled = not can_ship


func _lesson_item() -> String:
	return SAFE_LESSON_ID if lesson < Lesson.PICK_FAST else FAST_LESSON_ID


func _on_buffer_warning() -> void:
	if lesson == Lesson.WAIT_FAST:
		set_lesson(Lesson.STABILIZE)


func _on_stabilized() -> void:
	if lesson == Lesson.STABILIZE:
		set_lesson(Lesson.FINISH_FAST)


func show_tutorial_ad() -> void:
	set_lesson(Lesson.AD)
	ad_body.text = TUTORIAL_AD
	popup_ad.reset_size()
	popup_ad.position = (get_viewport_rect().size - popup_ad.size) / 2.0
	popup_ad.visible = true


func _on_close_ad_pressed() -> void:
	popup_ad.visible = false
	if lesson == Lesson.AD:
		finish_tutorial()


func finish_tutorial() -> void:
	tutorial_done = true
	burner_slot_1.hold_warning = false
	set_lesson(Lesson.NONE)
	set_world_paused(false)  # starts the clock, orders and random ads


func refresh_ready_label() -> void:
	var parts: Array[String] = []
	for item_id in ready_discs:
		if ready_discs[item_id] >0:
			parts.append("%dx %s" % [ready_discs[item_id], CATALOG[item_id]["title"]])
	ready_label.text = "Ready to Ship: " + (", ".join(parts) if parts else "None")
	


func _on_order_spawn_timer_timeout() -> void:
	if order_list.get_child_count() >= MAX_ORDERS:
		return
	
	spawn_order(owned_ids.pick_random())


func spawn_order(item_id: String) -> void:
	var card := ORDER_CARD_SCENE.instantiate()
	order_list.add_child(card)
	card.setup(item_id, CATALOG[item_id])
	card.ship_clicked.connect(_on_ship_clicked)
	card.order_expired.connect(_on_order_expired)
	card.set_process(lesson == Lesson.NONE and tutorial_done)  # no patience drain in lessons


func _on_ship_clicked(card:PanelContainer,item_id:String) -> void:
	if ready_discs.get(item_id,0) <= 0:
		selected_label.text = "No burned disc, available for this order"
		flash_screen()
		return
	ready_discs[item_id] -= 1
	money += CATALOG[item_id]["sell_price"]
	orders_shipped_total += 1
	refresh_top_bar()
	refresh_ready_label()
	card.queue_free()
	if lesson == Lesson.SHIP_SAFE:
		spawn_order(FAST_LESSON_ID)
		set_lesson(Lesson.PICK_FAST)
	elif lesson == Lesson.SHIP_FAST:
		show_tutorial_ad()
	check_bankrupt()


func _on_order_expired(_card:PanelContainer) -> void:
	selected_label.text = "Order expired !!"


# --- DAY CLOCK AND SHOP (stage 3) ---
func _on_day_timer_timeout() -> void:
	day_seconds_left -= 1
	day_timer_label.text = "[Mail: %ds]" % day_seconds_left
	if day_seconds_left <= 0:
		end_day()


func end_day() -> void:
	set_world_paused(true)
	if day >= MAX_DAYS:
		show_end_screen(money >= TARGET_MONEY)
		return
	shop_overlay.visible = true
	refresh_shop()


func refresh_shop() -> void:
	shop_money_label.text = "Available Funds: $%d" % money
	for child in shop_items.get_children():
		child.queue_free()
	add_shop_button("Buy 10 Blank Discs ($%d)" % BLANK_PACK_COST, BLANK_PACK_COST, func():
		blank_discs += 10
	)
	if has_ad_blocker:
		add_locked_shop_button("Pop-Up Blocker (installed)")
	else:
		add_shop_button("Pop-Up Blocker ($%d)" % AD_BLOCKER_COST, AD_BLOCKER_COST, func():
			has_ad_blocker = true
		)
	add_locked_shop_button("2nd DVD Burner (unavailable)")
	for item_id in CATALOG.keys():
		if item_id in owned_ids:
			continue
		var item: Dictionary = CATALOG[item_id]
		var cost: int = item["unlock_cost"]
		add_shop_button("Unlock [%s] %s ($%d)" % [item["type"], item["title"], cost], cost, func():
			owned_ids.append(item_id)
		)


func add_shop_button(label_text: String, cost: int, on_buy: Callable) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.disabled = money < cost
	btn.pressed.connect(func():
		money -= cost
		on_buy.call()
		refresh_top_bar()
		refresh_collection()
		refresh_shop()
	)
	shop_items.add_child(btn)


# A greyed entry the player can see but not buy.
func add_locked_shop_button(label_text: String) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.disabled = true
	shop_items.add_child(btn)


func _start_next_day() -> void:
	shop_overlay.visible = false
	day += 1
	day_seconds_left = DAY_LENGTH_SEC
	for child in order_list.get_children():
		child.queue_free()
	burner_slot_1.reset_to_idle()
	set_world_paused(false)
	refresh_top_bar()
	check_bankrupt()


func set_world_paused(paused: bool) -> void:
	var hold := paused or not tutorial_done
	order_spawn_timer.paused = hold
	day_timer.paused = hold
	popup_timer.paused = hold
	if paused:
		popup_ad.visible = false
	var mode := Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	order_list.process_mode = mode
	burner_slot_1.process_mode = mode
	# music only while the game is actually being played
	if not paused and not bg_music.has_stream_playback():
		bg_music.play(MUSIC_START_SEC)
	bg_music.stream_paused = paused


# --- START SCREEN, ENDINGS AND FEEDBACK (stage 4a) ---
func show_start_screen() -> void:
	set_world_paused(true)
	start_text.text = "FINAL NOTICE: your domain expires in %d days.\n\nBurn discs, ship orders and reach $%d\nby the end of day %d to renew discmail99.com.\n\nYou start with $%d and %d blank discs." % [
		MAX_DAYS, TARGET_MONEY, MAX_DAYS, money, blank_discs
	]
	start_overlay.visible = true


func _on_start_pressed() -> void:
	start_overlay.visible = false
	if not has_connected:
		has_connected = true
		await play_dialup()
	set_world_paused(false)
	if not tutorial_done:
		start_tutorial()


func play_dialup() -> void:
	loading_overlay.visible = true
	sfx_dialup.play()
	var tween := create_tween()
	tween.tween_method(_set_loading_progress, 0.0, 100.0, sfx_dialup.stream.get_length())
	await tween.finished
	sfx_dialup.stop()
	loading_overlay.visible = false


func _set_loading_progress(percent: float) -> void:
	loading_bar.value = percent
	var step := "DIALING 56K MODEM..."
	if percent >= 80.0:
		step = "CONNECTED!"
	elif percent >= 40.0:
		step = "HANDSHAKING..."
	loading_label.text = "%s  %d%%" % [step, int(percent)]


func show_end_screen(won: bool) -> void:
	set_world_paused(true)
	shop_overlay.visible = false
	end_overlay.visible = true
	if won:
		sfx_win.play()
	else:
		sfx_popup.play()  # same sting as the pop-up ad
	end_title.text = "DOMAIN RENEWED! YOU SURVIVED '99!" if won else "DOMAIN EXPIRED!"
	end_stats.text = "Final Cash: $%d of $%d\nOrders Shipped: %d\nTitles Owned: %d" % [
		money, TARGET_MONEY, orders_shipped_total, owned_ids.size()
	]


# Ends the game early only when there is no way left to earn money.
func check_bankrupt() -> void:
	for count in ready_discs.values():
		if count > 0:
			return
	if burner_slot_1.state != burner_slot_1.State.IDLE:
		return
	if blank_discs > 0 or money >= BLANK_PACK_COST:
		return
	show_end_screen(false)


func flash_screen() -> void:
	background.color = Color("#ffffff")
	await get_tree().create_timer(0.08).timeout
	background.color = normal_background


# --- POP-UP ADS (stage 4b) ---
# one place for everything that follows the ad appearing or going away
func _on_popup_visibility_changed() -> void:
	ad_shield.visible = popup_ad.visible
	if popup_ad.visible:
		sfx_popup.play()
	else:
		sfx_popup.stop()


func _on_popup_timer_timeout() -> void:
	# random ads only after the lessons
	if has_ad_blocker or popup_ad.visible or not tutorial_done:
		return
	ad_body.text = AD_MESSAGES.pick_random()
	var view := get_viewport_rect().size
	popup_ad.position = Vector2(
		randf_range(40.0, view.x - 360.0),
		randf_range(60.0, view.y - 200.0))
	popup_ad.visible = true
