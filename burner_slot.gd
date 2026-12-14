extends PanelContainer

signal burn_requested(slot:PanelContainer,is_fast:bool)
signal burn_finished(item_id:String)
signal burn_failed()
signal buffer_warning()
signal stabilized()

enum State { IDLE, BURNING, BUFFER_WARNING }
var state: State = State.IDLE

@export var drive_name: String = "DRIVE A"

@onready var status_label: Label = %StatusLabel
@onready var burn_bar: ProgressBar = %BurnBar
@onready var burn_2x_btn: Button = %Burn2xBtn
@onready var burn_8x_btn: Button = %Burn8xBtn
@onready var stabilize_btn: Button = %StabilizeBtn
@onready var sfx_burn: AudioStreamPlayer = %SfxBurn
@onready var buffer_label: Label = %BufferLabel
@onready var buffer_bar: ProgressBar = %BufferBar

var current_item_id: String = ""
var current_title: String = ""
var elapsed: float = 0.0
var duration: float = 12.0
var has_triggered_warning: bool = false
var warning_trigger_at: float = 0.0
var warning_timer: float = 0.0

const SAFE_SEC: float = 8.0
const FAST_SEC: float = 3.0
const WARNING_SEC: float = 2.0  # time to click STABILIZE before the buffer is empty
const BUFFER_LOW: float = 20.0  # buffer level that raises the warning
const BUFFER_AFTER: float = 60.0  # where a stabilized burn ends up

var is_fast_burn: bool = false
# set by the tutorial: the warning waits for the player instead of counting down
var hold_warning: bool = false
var allow_2x: bool = true
var allow_8x: bool = true

func start_burn(item_id:String,title:String, is_fast:bool) -> void:
	current_item_id = item_id
	current_title = title
	elapsed = 0.0
	duration = FAST_SEC if is_fast else SAFE_SEC
	has_triggered_warning = not is_fast
	warning_trigger_at = randf_range(0.5, 0.8) * duration
	state = State.BURNING
	sfx_burn.play()
	burn_bar.max_value = duration
	burn_bar.value = 0.0
	is_fast_burn = is_fast
	set_buffer(100.0)
	burn_2x_btn.disabled = true
	burn_8x_btn.disabled = true
	stabilize_btn.visible = false
	status_label.text = "%s: BURNING %s..." % [drive_name, title]
	
func _process(delta: float) -> void:
	if state == State.BURNING:
		elapsed += delta
		burn_bar.value = elapsed
		
		if elapsed >= duration:
			burn_finished.emit(current_item_id)
			reset_to_idle()
			return
		
		# 2x: the PC keeps up, so the buffer stays full. 8x: it drains.
		if is_fast_burn:
			if not has_triggered_warning:
				set_buffer(lerpf(100.0, BUFFER_LOW, elapsed / warning_trigger_at))
			else:
				var rest := (elapsed - warning_trigger_at) / (duration - warning_trigger_at)
				set_buffer(lerpf(100.0, BUFFER_AFTER, clampf(rest, 0.0, 1.0)))
		
		if not has_triggered_warning and elapsed >= warning_trigger_at:
			has_triggered_warning = true
			state = State.BUFFER_WARNING
			warning_timer = WARNING_SEC
			set_buffer(BUFFER_LOW)
			stabilize_btn.visible = true
			status_label.text = "%s: ! BUFFER UNDERRUN !" % drive_name
			buffer_warning.emit()
			return
	elif state == State.BUFFER_WARNING and not hold_warning:
		warning_timer -= delta
		set_buffer(BUFFER_LOW * maxf(warning_timer, 0.0) / WARNING_SEC)
		if warning_timer <= 0.0:
			reset_to_idle("! BURN FAILED !")
			burn_failed.emit()

func _on_stabilize_pressed() -> void:
	if state == State.BUFFER_WARNING:
		state = State.BURNING
		stabilize_btn.visible = false
		status_label.text = "%s: BURNING %s..." % [drive_name, current_title]
		set_buffer(100.0)
		stabilized.emit()
		
func reset_to_idle(msg:String = "IDLE") -> void:
	state = State.IDLE
	sfx_burn.stop()
	current_item_id = ""
	burn_bar.value = 0.0
	set_buffer(100.0)
	burn_2x_btn.disabled = not allow_2x
	burn_8x_btn.disabled = not allow_8x
	stabilize_btn.visible = false
	status_label.text = "%s: %s" % [drive_name, msg]
	
	
func _ready() -> void:
	burn_2x_btn.pressed.connect(func(): burn_requested.emit(self,false))
	burn_8x_btn.pressed.connect(func(): burn_requested.emit(self,true))
	stabilize_btn.pressed.connect(_on_stabilize_pressed)
	burn_2x_btn.text = "2x: %ds, SAFE" % SAFE_SEC
	burn_8x_btn.text = "8x: %ds, MAY JAM" % FAST_SEC
	sfx_burn.finished.connect(sfx_burn.play)  # loop until the burn ends
	reset_to_idle()


func set_buffer(percent: float) -> void:
	buffer_bar.value = percent
	buffer_label.text = "BUFFER %3d%%" % int(percent)


func set_speed_locks(can_2x: bool, can_8x: bool) -> void:
	allow_2x = can_2x
	allow_8x = can_8x
	if state == State.IDLE:
		burn_2x_btn.disabled = not allow_2x
		burn_8x_btn.disabled = not allow_8x
