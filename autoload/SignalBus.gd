extends Node

# Global signal bus.
# Autoloads MUST extend Node - the engine adds them as children of the scene tree root,
# so RefCounted scripts fail to instantiate here.

signal take_damage(amount : float)
signal change_class(class_id: int)
signal set_name(nametag: String)
