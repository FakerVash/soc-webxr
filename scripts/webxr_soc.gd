extends Node3D
## SOC WebXR: gestión de sesión WebXR, vista en 3ra persona con personaje animado y contador de FPS.

const COLORES_VIDEOWALL: Array[Color] = [
	Color(0.85, 0.12, 0.1, 1.0), # alerta crítica
	Color(0.95, 0.6, 0.05, 1.0), # advertencia
	Color(0.1, 0.75, 0.3, 1.0),  # normal
	Color(0.1, 0.4, 0.9, 1.0),   # informativo
]
const VELOCIDAD_MOVIMIENTO := 3.2
const VELOCIDAD_GIRO_TECLAS := 2.0
const SENSIBILIDAD_RATON := 0.005
const LIMITE_X := 5.4
const LIMITE_Z := 7.4
const INTERVALO_FPS := 0.25
const DISTANCIA_CAMARA_3P := 2.6
const ALTURA_CAMARA_3P := 1.65

var webxr_interface: XRInterface = null
var sesion_activa := false
var _acumulado := 0.0
var _frames := 0
var _indice_color := 0
var _yaw_camara := 0.0
var _pitch_camara := -0.18

@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var xr_camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var fps_label_3d: Label3D = $XROrigin3D/XRCamera3D/FpsLabel3D
@onready var btn_entrar_rv: Button = $HUD/BtnEntrarRV
@onready var label_estado: Label = $HUD/LabelEstado
@onready var fps_label_2d: Label = $HUD/FpsLabel2D
@onready var pantalla_videowall: MeshInstance3D = $VideoWall/Pantalla
@onready var personaje: CharacterBody3D = $Personaje


func _ready() -> void:
	btn_entrar_rv.pressed.connect(_on_btn_entrar_rv_pressed)
	_actualizar_camara_3ra_persona(1.0)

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
	if not webxr_interface.initialize():
		sesion_activa = false
		btn_entrar_rv.disabled = false
		push_error("WebXR initialize() devolvió false: %s" % label_estado.text)


func _on_session_started() -> void:
	sesion_activa = true
	get_viewport().use_xr = true
	btn_entrar_rv.visible = false
	label_estado.text = "Sesión WebXR iniciada."
	xr_origin.position = Vector3(0.0, 0.0, 3.0)
	xr_origin.rotation = Vector3.ZERO
	xr_camera.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0))


func _on_session_ended() -> void:
	sesion_activa = false
	get_viewport().use_xr = false
	btn_entrar_rv.visible = true
	btn_entrar_rv.disabled = false
	_actualizar_camara_3ra_persona(1.0)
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
		_mover_personaje_3p(delta)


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


func _mover_personaje_3p(delta: float) -> void:
	var giro := 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		giro += 1.0
	if Input.is_physical_key_pressed(KEY_E):
		giro -= 1.0
	_yaw_camara += giro * VELOCIDAD_GIRO_TECLAS * delta

	var entrada := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		entrada.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		entrada.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		entrada.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		entrada.x += 1.0

	var caminando := entrada.length_squared() > 0.0
	if caminando:
		var basis_cam := Basis(Vector3.UP, _yaw_camara)
		var dir_mundo := (basis_cam * Vector3(entrada.x, 0.0, entrada.y)).normalized()
		personaje.velocity.x = dir_mundo.x * VELOCIDAD_MOVIMIENTO
		personaje.velocity.z = dir_mundo.z * VELOCIDAD_MOVIMIENTO
		# El modelo mira hacia +Z, por lo que atan2(x, z) lo alinea en la dirección de marcha.
		var angulo_objetivo := atan2(dir_mundo.x, dir_mundo.z)
		personaje.rotation.y = lerp_angle(personaje.rotation.y, angulo_objetivo, clampf(delta * 12.0, 0.0, 1.0))
	else:
		personaje.velocity.x = 0.0
		personaje.velocity.z = 0.0

	if not personaje.is_on_floor():
		personaje.velocity.y -= 9.8 * delta
	else:
		personaje.velocity.y = 0.0
	personaje.move_and_slide()

	if personaje.has_method(&"actualizar_animacion"):
		personaje.actualizar_animacion(caminando, delta)

	_actualizar_camara_3ra_persona(delta)


func _actualizar_camara_3ra_persona(delta: float) -> void:
	var objetivo := personaje.position + Vector3(0.0, 1.15, 0.0)
	var offset_rotado := Basis(Vector3.UP, _yaw_camara) * Vector3(0.0, 0.0, DISTANCIA_CAMARA_3P)
	var pos_cam := personaje.position + offset_rotado
	pos_cam.y = clampf(ALTURA_CAMARA_3P - sin(_pitch_camara) * 1.1, 0.6, 3.5)
	var espacio := get_world_3d().direct_space_state
	if espacio != null:
		var query := PhysicsRayQueryParameters3D.create(objetivo, pos_cam)
		query.exclude = [personaje.get_rid()]
		var hit := espacio.intersect_ray(query)
		if not hit.is_empty():
			pos_cam = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.2

	xr_origin.position = xr_origin.position.lerp(Vector3(pos_cam.x, 0.0, pos_cam.z), clampf(delta * 14.0, 0.0, 1.0))
	xr_origin.rotation = Vector3.ZERO
	xr_camera.position = Vector3(0.0, pos_cam.y, 0.0)
	var objetivo := personaje.position + Vector3(0.0, 1.15, 0.0)
	if xr_camera.global_position.distance_squared_to(objetivo) > 0.01:
		xr_camera.look_at(objetivo, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if sesion_activa:
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_yaw_camara -= event.relative.x * SENSIBILIDAD_RATON
		_pitch_camara = clampf(_pitch_camara - event.relative.y * SENSIBILIDAD_RATON, -0.55, 0.35)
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
