extends RefCounted
## Silent MJPEG AVI for diagnostic rendered frames. No interpolation or audio.
static func le(v:int)->PackedByteArray:
	var b:=PackedByteArray();b.resize(4);b.encode_u32(0,v);return b
static func words(values:Array)->PackedByteArray:
	var b:=PackedByteArray()
	for v in values:b.append_array(le(v))
	return b
static func chunk(id:String,bytes:PackedByteArray)->PackedByteArray:
	var b:=id.to_ascii_buffer();b.append_array(le(bytes.size()));b.append_array(bytes)
	if bytes.size()%2:b.append(0)
	return b
static func list_chunk(kind:String,body:PackedByteArray)->PackedByteArray:
	var b:=kind.to_ascii_buffer();b.append_array(body);return chunk("LIST",b)
static func encode(frames:Array,w:int,h:int,fps:int)->PackedByteArray:
	if frames.is_empty() or w<1 or h<1 or fps<1:return PackedByteArray()
	var mov:=PackedByteArray();var idx:=PackedByteArray();var largest:=0
	for frame in frames:
		var jpg:PackedByteArray=frame;largest=maxi(largest,jpg.size())
		idx.append_array("00dc".to_ascii_buffer());idx.append_array(words([16,4+mov.size(),jpg.size()]))
		mov.append_array(chunk("00dc",jpg))
	var avih:=words([roundi(1000000.0/fps),largest*fps,0,16,frames.size(),0,1,largest,w,h,0,0,0,0])
	var strh:="vidsMJPG".to_ascii_buffer();strh.append_array(words([0,0,0,1,fps,0,frames.size(),largest,0xffffffff,0,0,(h<<16)|w]))
	var strf:=PackedByteArray();strf.append_array(words([40,w,h,0x180001]));strf.append_array("MJPG".to_ascii_buffer());strf.append_array(words([w*h*3,0,0,0,0]))
	var stream:=chunk("strh",strh);stream.append_array(chunk("strf",strf))
	var headers:=chunk("avih",avih);headers.append_array(list_chunk("strl",stream))
	var riff:="AVI ".to_ascii_buffer();riff.append_array(list_chunk("hdrl",headers));riff.append_array(list_chunk("movi",mov));riff.append_array(chunk("idx1",idx))
	return chunk("RIFF",riff)
