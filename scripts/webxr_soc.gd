extends Node3D
## SOC WebXR: gestión de sesión WebXR, modo ventana, navegación y contador de FPS.

const COLORES_VIDEOWALL: Array[Color] = [
	Color(0.85, 0.12, 0.1, 1.0), # alerta crítica
	Color(0.95, 0.6, 0.05, 1.0), # advertencia
	Color(0.1, 0.75, 0.3, 1.0),  # normal
	Color(0.1, 0.4, 0.9, 1.0),   # informativo
]
const VELOCIDAD_MOVIMIENTO := 3.0
const VELOCIDAD_GIRO_TECLAS := 1.8
const SENSIBILIDAD_RATON := 0.004
const LIMITE_X := 5.5
const LIMITE_Z := 7.5
const INTERVALO_FPS := 0.25

var webxr_interface: XRInterface = null
var sesion_activa := false
var _acumulado := 0.0
var _frames := 0
var _indice_color := 0

@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var xr_camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var fps_label_3d: Label3D = $XROrigin3D/XRCamera3D/FpsLabel3D
@onready var btn_entrar_rv: Button = $HUD/BtnEntrarRV
@onready var label_estado: Label = $HUD/LabelEstado
@onready var fps_label_2d: Label = $HUD/FpsLabel2D
@onready var pantalla_videowall: MeshInstance3D = $VideoWall/Pantalla


func _ready() -> void:
	btn_entrar_rv.pressed.connect(_on_btn_entrar_rv_pressed)
	webxr_interface = XRServer.find_interface("WebXR")
	if webxr_interface == null:
		_modo_ventana("Modo ventana: este dispositivo/navegador no soporta WebXR (interfaz no disponible).")
		return
	webxr_interface.session_supported.connect(_on_session_supported)
	webxr_interface.session_started.connect(_on_session_started)
	webxr_interface.session_ended.connect(_on_session_ended)
	webxr_interface.session_failed.connect(_on_session_failed)
	btn_entrar_rv.disabled = true
	label_estado.text = "Comprobando soporte de WebXR..."
	# Solo consulta soporte; NO inicializa la sesión (requiere gesto del usuario).
	webxr_interface.is_session_supported("immersive-vr")


func _modo_ventana(mensaje: String) -> void:
	label_estado.text = mensaje
	btn_entrar_rv.disabled = true
	btn_entrar_rv.visible = true


func _on_session_supported(session_mode: String, supported: bool) -> void:
	if session_mode != "immersive-vr":
		return
	if supported:
		btn_entrar_rv.disabled = false
		label_estado.text = "WebXR listo: pulsa \"Entrar en RV\"."
	else:
		_modo_ventana("Modo ventana: este dispositivo no soporta WebXR (immersive-vr).")


func _on_btn_entrar_rv_pressed() -> void:
	if webxr_interface == null:
		_modo_ventana("Error: interfaz WebXR no disponible.")
		return
	webxr_interface.session_mode = "immersive-vr"
	webxr_interface.requested_reference_space_types = "bounded-floor, local-floor, local"
	webxr_interface.required_features = "local-floor"
	webxr_interface.optional_features = "bounded-floor"
	label_estado.text = "Solicitando sesión WebXR..."
	# Llamada dentro del gesto del usuario (clic/toque en el botón).
	if not webxr_interface.initialize():
		# session_failed ya mostró el motivo real en LabelEstado; no lo sobrescribimos.
		sesion_activa = false
		btn_entrar_rv.disabled = false
		push_error("WebXR initialize() devolvió false: %s" % label_estado.text)


func _on_session_started() -> void:
	sesion_activa = true
	get_viewport().use_xr = true
	btn_entrar_rv.visible = false
	label_estado.text = "Sesión WebXR iniciada."
	xr_camera.rotation = Vector3.ZERO


func _on_session_ended() -> void:
	sesion_activa = false
	get_viewport().use_xr = false
	btn_entrar_rv.visible = true
	btn_entrar_rv.disabled = false
	xr_camera.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0))
	label_estado.text = "Sesión WebXR finalizada. Volviste al modo ventana."


func _on_session_failed(message: String) -> void:
	sesion_activa = false
	get_viewport().use_xr = false
	btn_entrar_rv.visible = true
	btn_entrar_rv.disabled = false
	label_estado.text = "Error de WebXR: %s" % message


func _process(delta: float) -> void:
	_actualizar_fps(delta)
	if not sesion_activa:
		_mover_ventana(delta)


func _actualizar_fps(delta: float) -> void:
	_acumulado += delta
	_frames += 1
	if _acumulado < INTERVALO_FPS:
		return
	var ms := (_acumulado / float(_frames)) * 1000.0
	var texto := "FPS: %d | %.1f ms" % [Engine.get_frames_per_second(), ms]
	fps_label_2d.text = texto
	fps_label_3d.text = texto
	_acumulado = 0.0
	_frames = 0


func _mover_ventana(delta: float) -> void:
	var giro := 0.0
	if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_LEFT):
		giro += 1.0
	if Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_RIGHT):
		giro -= 1.0
	xr_origin.rotate_y(giro * VELOCIDAD_GIRO_TECLAS * delta)

	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.z += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		dir.x += 1.0
	if dir != Vector3.ZERO:
		var mov := xr_origin.global_transform.basis * dir.normalized() * VELOCIDAD_MOVIMIENTO * delta
		var pos := xr_origin.position + Vector3(mov.x, 0.0, mov.z)
		pos.x = clampf(pos.x, -LIMITE_X, LIMITE_X)
		pos.z = clampf(pos.z, -LIMITE_Z, LIMITE_Z)
		xr_origin.position = pos


func _unhandled_input(event: InputEvent) -> void:
	if sesion_activa:
		return
	# Arrastrar con botón izquierdo (o un dedo en pantalla táctil emulada como ratón).
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		xr_origin.rotate_y(-event.relative.x * SENSIBILIDAD_RATON)
		xr_camera.rotation.x = clampf(xr_camera.rotation.x - event.relative.y * SENSIBILIDAD_RATON, -1.2, 1.2)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		cambiar_color_videowall(COLORES_VIDEOWALL[_indice_color % COLORES_VIDEOWALL.size()])
		_indice_color += 1


## Cambia en vivo el color del VideoWall (material "MatVideoWall").
func cambiar_color_videowall(color: Color) -> void:
	var mat := pantalla_videowall.get_surface_override_material(0) as StandardMaterial3D
	if mat == null:
		return
	mat.albedo_color = color
	mat.emission = color
