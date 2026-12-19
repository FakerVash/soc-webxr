extends CharacterBody3D
## Controla la animación procedural de caminar del personaje Inkling.

const VELOCIDAD_CICLO := 9.0
const AMP_PIERNA := 0.55
const AMP_BRAZO := 0.42
const REBOTE_CUERPO := 0.035
const SUAVIZADO := 12.0

var _tiempo := 0.0
var _peso := 0.0
var _altura_base_cuerpo := 0.78

@onready var _modelo: Node3D = $Modelo
var _cuerpo: Node3D
var _torso: Node3D
var _brazo_der: Node3D
var _brazo_izq: Node3D
var _pierna_der: Node3D
var _pierna_izq: Node3D


func _ready() -> void:
	_cuerpo = _modelo.find_child("Cuerpo", true, false) as Node3D
	_torso = _modelo.find_child("TorsoCabeza", true, false) as Node3D
	_brazo_der = _modelo.find_child("BrazoDer", true, false) as Node3D
	_brazo_izq = _modelo.find_child("BrazoIzq", true, false) as Node3D
	_pierna_der = _modelo.find_child("PiernaDer", true, false) as Node3D
	_pierna_izq = _modelo.find_child("PiernaIzq", true, false) as Node3D
	if _cuerpo != null:
		_altura_base_cuerpo = _cuerpo.position.y


## Actualiza la animación de caminar según si el personaje se está moviendo.
func actualizar_animacion(caminando: bool, delta: float) -> void:
	var objetivo := 1.0 if caminando else 0.0
	_peso = lerpf(_peso, objetivo, clampf(delta * SUAVIZADO, 0.0, 1.0))

	if _peso > 0.01:
		_tiempo += delta * VELOCIDAD_CICLO
	else:
		_tiempo = 0.0

	var s := sin(_tiempo) * _peso
	var rebote := absf(sin(_tiempo)) * REBOTE_CUERPO * _peso

	if _pierna_der != null:
		_pierna_der.rotation.x = s * AMP_PIERNA
	if _pierna_izq != null:
		_pierna_izq.rotation.x = -s * AMP_PIERNA
	if _brazo_izq != null:
		_brazo_izq.rotation.x = s * AMP_BRAZO
	if _brazo_der != null:
		_brazo_der.rotation.x = -s * (AMP_BRAZO * 0.45)
	if _cuerpo != null:
		_cuerpo.position.y = _altura_base_cuerpo + rebote
	if _torso != null:
		_torso.rotation.x = 0.08 * _peso
		_torso.rotation.z = cos(_tiempo) * 0.03 * _peso
