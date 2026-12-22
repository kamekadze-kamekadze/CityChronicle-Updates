extends SceneTree
const Host = preload("res://host.gd")
const Save = preload("res://world_save.gd")
const Owner := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
func _initialize(): run.call_deferred()
func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("cc491-serialize") or FileAccess.file_exists(Host.PATH):
		quit(2); return
	var h := Host.new()
	assert(h.start(Owner,false).is_empty())
	h.request({"key":Owner,"name":"Контроль","start":h.prices.start[0],"look":0})
	var value: Dictionary = h.world.duplicate()
	var meta: Dictionary = Save.metadata(value,{"version":Save.SCHEMA,"_save":h.committed_meta},123456789)
	value.version = Save.SCHEMA
	value._save = meta
	var samples := [[],[]]
	# Alternate ordering to reduce warmup and machine load bias.
	for n in 40:
		for i in [n%2,1-n%2]:
			var t := Time.get_ticks_usec()
			var payload := JSON.stringify(value,"",i==0,true)
			samples[i].append(Time.get_ticks_usec()-t)
			var bytes := (Save.CHECKSUM_PREFIX+payload.sha256_text()+'",'+payload.substr(1)).to_utf8_buffer()
			var decoded: Dictionary = Save.decode(bytes)
			assert(decoded.status=="ok" and decoded.world.players[Owner].cash==value.players[Owner].cash and decoded.world.npc_047.agents.size()==176 and decoded.world._save.id==meta.id and int(decoded.world._save.revision)==int(meta.revision))
	for s in samples: s.sort()
	print("SAVE_SERIALIZATION_0491 sorted p50_us=",samples[0][19]," p95_us=",samples[0][37]," insertion order p50_us=",samples[1][19]," p95_us=",samples[1][37])
	quit()
