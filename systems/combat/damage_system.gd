class_name DamageSystem
extends RefCounted
## Aplica daño de forma independiente del modelo visual (Fase D).
## No conoce mallas, cámaras ni efectos: solo busca un HealthComponent en
## el objetivo y le descuenta vida. Así el mismo código sirve para el
## jugador, para NPC de PvE y para la resolución futura en servidor.


## Busca la salud de un objetivo: el propio nodo, su hijo "Health" o el
## grupo "damageable" (donde cada HealthComponent se registra en _ready).
static func find_health(target: Node) -> HealthComponent:
	if target == null:
		return null
	if target is HealthComponent:
		return target as HealthComponent
	# Primero el hijo "Health": entidades como NpcController también están en el
	# grupo "damageable" y no son un HealthComponent; devolver el cast ahí daría
	# null y el daño se perdería.
	var child := target.get_node_or_null("Health")
	if child is HealthComponent:
		return child as HealthComponent
	if target.is_in_group("damageable") and target is HealthComponent:
		return target as HealthComponent
	return null


## Aplica daño al objetivo. Devuelve true si había salud que dañar.
static func apply_damage(target: Node, amount: float, source: Node = null) -> bool:
	var health := find_health(target)
	if health == null:
		return false
	# La protección pertenece a la entidad, no al HealthComponent: todos los
	# orígenes de daño (NPC, colisiones o futuras armas) pasan por esta puerta.
	var entity := health.get_parent()
	if entity != null and entity.has_method("is_spawn_protected"):
		if bool(entity.call("is_spawn_protected")):
			return false
	return health.apply_damage(amount, source)
