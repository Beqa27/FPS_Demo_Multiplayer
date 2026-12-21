# Modular Class Shooter

A multiplayer, class-based shooter made in **Godot**. Player classes are data, tools are reusable classes, and the game is assembled from small parts that snap together like Lego bricks.

## Features

- **Three classes:** Scout, Sniper and Tank
- **Resource-driven stats** that attach to a player at runtime and change how it plays
- **Reusable tool classes**, such as stat fields, shared across the project
- **Multiplayer** built on Godot's high-level multiplayer API with `ENetMultiplayerPeer`
- **Modular design:** swap or add pieces without rewriting the player
- **Developer console** for running commands in-game while testing

## Classes

| Class | Role | Playstyle |
|---|---|---|
| **Scout** | Flanker | Fast and fragile: get in, hit, get out |
| **Sniper** | Marksman | Long range and high damage per shot, punished up close |
| **Tank** | Frontline | Slow and durable: soaks damage and holds ground |

## Resource-based class system

Each class is a `Resource` saved as a `.tres` file. The player scene has no hard-coded class: assign a resource and the player takes on its stats.

![Godot nodes holding resources](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/scripting/img/nodes_resources.webp)

*Nodes provide behavior, resources hold data. Image from the [Godot Engine documentation](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html), CC BY 3.0.*

```gdscript
# class_stats.gd
class_name ClassStats
extends Resource

@export var display_name: String
@export var max_health: int = 100
@export var move_speed: float = 5.0
@export var damage: int = 20
```

```gdscript
# player.gd
class_name Player
extends CharacterBody3D

@export var stats: ClassStats

var health: int
var move_speed: float

func _ready() -> void:
    if stats:
        apply_class(stats)

func apply_class(new_stats: ClassStats) -> void:
    stats = new_stats
    health = stats.max_health
    move_speed = stats.move_speed
```

Values that change during play, such as current health, live on the player. The resource stays untouched, so players who share a class don't share damage.

## Reusable tool classes

Common building blocks are written once as named classes and reused wherever they're needed. A stat field, for example, can drive health, ammo or stamina.

```gdscript
# stat_field.gd
class_name StatField
extends Resource

signal changed_value(current: int, maximum: int)

@export var maximum: int = 100
var current: int

func reset() -> void:
    current = maximum
    changed_value.emit(current, maximum)

func modify(amount: int) -> void:
    current = clampi(current + amount, 0, maximum)
    changed_value.emit(current, maximum)
```

Each player should `duplicate()` a `StatField` before using it, because Godot shares loaded resources by default.

## Multiplayer

Networking uses `ENetMultiplayerPeer` with Godot's high-level multiplayer API (RPCs and multiplayer authority). One player hosts and the others join by IP address.

```gdscript
const PORT := 7000
const MAX_PLAYERS := 8

func host_game() -> Error:
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_server(PORT, MAX_PLAYERS)
    if error == OK:
        multiplayer.multiplayer_peer = peer
    return error

func join_game(address: String) -> Error:
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_client(address, PORT)
    if error == OK:
        multiplayer.multiplayer_peer = peer
    return error
```

ENet runs over UDP. To play over the internet, the host needs to forward the game's UDP port.

## Modular, Lego-style design

The game is assembled from independent bricks:

```
Player scene
 ├── ClassStats resource   (Scout / Sniper / Tank)
 ├── StatField             (health, ammo, ...)
 ├── Tools / weapons
 └── Networking
```

**Adding a new class:**

1. In the FileSystem dock, choose **New > Resource** and pick `ClassStats`.
2. Fill in its values in the Inspector.
3. Save it as a `.tres` file.
4. Assign it to a player, or call `apply_class()` at runtime.

## Getting started

1. Clone this repository.
2. In the Godot Project Manager, click **Import** and select `project.godot`.
3. Press **F5** to run.

**Testing multiplayer on one machine:** open **Debug > Customize Run Instances**, run two instances, host in one and join `127.0.0.1` in the other.
