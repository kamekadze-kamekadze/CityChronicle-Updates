extends RefCounted
## Godot 4.7.2 JavaClassWrapper stores its class cache and latest exception on
## the singleton, not per-thread. Serialize application-owned bridge sequences.
static var mutex := Mutex.new()
