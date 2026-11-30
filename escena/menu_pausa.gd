extends CanvasLayer

#Menu de pausa durante la partida

@onready var btn_reanudar: Button = $Centro/Panel/VBox/Reanudar
@onready var btn_reiniciar: Button = $Centro/Panel/VBox/Reiniciar
@onready var btn_guardar_salir: Button = $Centro/Panel/VBox/GuardarSalir

func _ready() -> void:
	visible = false
	btn_reanudar.pressed.connect(_on_reanudar_pressed)
	btn_reiniciar.pressed.connect(_on_reiniciar_pressed)
	btn_guardar_salir.pressed.connect(_on_guardar_salir_pressed)

func _unhandled_input(evento: InputEvent) -> void:
	if get_viewport().is_input_handled():
		return
	if not evento.is_action_pressed("pausa"):
		return

	#No pausar si la partida ya termino (el HUD gestiona la salida)
	var hud := get_node_or_null("../HUD")
	if hud != null and hud.has_method("esta_terminado") and hud.esta_terminado():
		return

	get_viewport().set_input_as_handled()
	if visible:
		_reanudar()
	else:
		_pausar()

func _pausar() -> void:
	visible = true
	get_tree().paused = true
	btn_reanudar.grab_focus()

func _reanudar() -> void:
	visible = false
	get_tree().paused = false

func _on_reanudar_pressed() -> void:
	_reanudar()

func _on_reiniciar_pressed() -> void:
	Guardado.borrar()
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_guardar_salir_pressed() -> void:
	var jugador := get_tree().get_first_node_in_group("jugador")
	var generador := get_node_or_null("../Nivel1/Generador")
	var contenedor := get_node_or_null("../Nivel1/Entidades")
	var hud := get_node_or_null("../HUD")
	var extras := {}
	if hud != null and hud.has_method("datos_guardado"):
		extras = hud.datos_guardado()
	Guardado.guardar(jugador, generador, contenedor, extras)
	get_tree().paused = false
	get_tree().quit()