extends PanelContainer

signal ship_clicked(card: PanelContainer, item_id: String)
signal order_expired(card: PanelContainer)

const MAX_PATIENCE: float = 30.0

@onready var order_title: Label = %OrderTitle
@onready var order_pay: Label = %OrderPay
@onready var ship_button: Button = %ShipButton
@onready var patience_bar: ProgressBar = %PatienceBar

var item_id:String = ""
var patience: float = MAX_PATIENCE

func _ready() -> void:
	ship_button.pressed.connect(func(): ship_clicked.emit(self,item_id))

func setup(id:String,data:Dictionary) -> void:
	item_id = id
	order_title.text = "WANTS: %s" %data["title"]
	order_pay.text = "Pay: $%d" %data["sell_price"]
	patience_bar.max_value = MAX_PATIENCE
	patience_bar.value = MAX_PATIENCE

func _process(delta: float) -> void:
	patience -=delta
	patience_bar.value=patience
	if patience <= 0.0:
		set_process(false)
		order_expired.emit(self)
		queue_free()


	
	
