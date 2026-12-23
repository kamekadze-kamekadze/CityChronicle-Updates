extends SceneTree
## Test real production intent decision/dispatch code through injectable mock
## Java bridge; Android-only JNI/Package Installer UI remains hardware QA.
const Gate=preload("res://perf/android_bridge_gate.gd")
const Installer=preload("res://perf/android_apk_installer.gd")
const P="/data/user/0/org.citychronicle.firstday/files/CityChronicle-update.apk"
const SIZE=161634931
var failures:=0
var results:Array[int]=[]
func check(ok:bool,label:String):
	if not ok: failures+=1; printerr("FAIL ",label)

class FakeUri extends RefCounted:
	var raw:String
	func _init(s):raw=s
	func getScheme():return raw.get_slice(":",0)
	func getAuthority():return raw.trim_prefix("content://").get_slice("/",0)

class FakeIntent extends RefCounted:
	var action:=""
	var data:Object
	var mime:=""
	var clip:Object
	var flags:=0
	func setAction(s):action=s
	func setData(u):data=u
	func setDataAndType(u,t):data=u;mime=t
	func setClipData(c):clip=c
	func addFlags(f):flags|=f

class FakeJava extends RefCounted:
	var exception
	var SDK_INT:=35
	var allowed = true
	var apk_size:=SIZE
	var descriptor_denied:=false
	var bad_authority:=false
	var closed:=false
	func get_exception():return exception
	func wrap(_name):exception=null;return self
	func Intent():exception=null;return FakeIntent.new()
	func parse(uri):exception=null;return FakeUri.new(uri)
	func File(_path):exception=null;return self
	func length():exception=null;return apk_size
	func getUriForFile(_a,authority,_f):
		exception=null
		return FakeUri.new("content://"+("bad" if bad_authority else authority)+"/CityChronicle-update.apk")
	func openFileDescriptor(_u,_mode):
		exception="java.io.FileNotFoundException" if descriptor_denied else null
		return null if descriptor_denied else self
	func getStatSize():exception=null;return apk_size
	func close():closed=true;exception=null
	func canRequestPackageInstalls():exception=null;return allowed
	func newRawUri(_label,_uri):exception=null;return RefCounted.new()

class FakeActivity extends RefCounted:
	var java:FakeJava
	var attempted:Array[String]=[]
	var fail_actions:Array[String]=[]
	var inline:=false
	var schedule_fail:=false
	func getPackageName():java.exception=null;return Installer.PACKAGE
	func getPackageManager():java.exception=null;return java
	func getContentResolver():java.exception=null;return java
	func runOnUiThread(work):
		java.exception="schedule failure" if schedule_fail else null
		if schedule_fail:return
		if inline:work.call()
		else:work.call_deferred()
	func startActivity(intent):
		attempted.append(intent.action)
		java.exception="ActivityNotFoundException" if intent.action in fail_actions else null

class FakeRuntime extends RefCounted:
	func createRunnableFromGodotCallable(callback):return callback

func _initialize():
	run.call_deferred()

func run():
	var j:=FakeJava.new()
	var a:=FakeActivity.new()
	a.java=j
	j.allowed=false
	var settings:Dictionary=Installer.prepare(j,a,P,SIZE)
	check(settings.error==OK and settings.permission_required and settings.intent.action==Installer.SETTINGS and settings.intent.data.raw=="package:"+Installer.PACKAGE and settings.intent.flags==0,"permission settings limited to install source")
	# Real Godot 4.7.2 Java boolean was returned as int in Android QA.
	j.allowed=0
	var int_denied:Dictionary=Installer.prepare(j,a,P,SIZE)
	check(int_denied.error==OK and int_denied.permission_required and int_denied.intent.action==Installer.SETTINGS,"JNI integer zero opens only permission settings")
	j.allowed=1
	var int_allowed:Dictionary=Installer.prepare(j,a,P,SIZE)
	check(int_allowed.error==OK and not int_allowed.permission_required and int_allowed.intent.action==Installer.INSTALL,"JNI integer one prepares verified installer")
	for invalid in [-1,2,0.0,1.0,"0","1",null]:
		j.allowed=invalid
		check(Installer.prepare(j,a,P,SIZE).error!=OK,"unexpected permission representation fails closed: %s"%[invalid])
	j.allowed=true
	var pair:Dictionary=Installer.prepare(j,a,P,SIZE)
	check(pair.error==OK and not pair.permission_required and pair.intent.action==Installer.INSTALL and pair.fallback.action==Installer.VIEW and pair.fallback.mime==Installer.MIME,"both system installer intent forms")
	check(pair.intent.flags==1 and pair.fallback.flags==1 and pair.intent.clip!=null and pair.fallback.clip!=null and j.closed,"read only ClipData grant + validated descriptor")
	check(pair.intent.data.getAuthority()==Installer.PACKAGE+".fileprovider","own FileProvider only")
	j.descriptor_denied=true
	check(Installer.prepare(j,a,P,SIZE).error!=OK,"descriptor denied is explicit")
	j.descriptor_denied=false
	j.bad_authority=true
	check(Installer.prepare(j,a,P,SIZE).error!=OK,"wrong authority rejected")
	j.bad_authority=false
	check(Installer.prepare(j,a,P,SIZE+1).error!=OK,"wrong size rejected")
	check(Installer.prepare(j,a,"/x/random.apk",SIZE).error!=OK,"unrelated APK rejected")
	await dispatch(j,a,pair,[],[Installer.INSTALL],OK,true)
	await dispatch(j,a,pair,[Installer.INSTALL],[Installer.INSTALL,Installer.VIEW],OK,false)
	await dispatch(j,a,pair,[Installer.INSTALL,Installer.VIEW],[Installer.INSTALL,Installer.VIEW],ERR_CANT_OPEN,false)
	await dispatch(j,a,settings,[],[Installer.SETTINGS],OK,false)
	# A synchronous runOnUiThread exception must not be reported as queued.
	a.schedule_fail=true
	Gate.mutex.lock()
	var failed:=Gate.queue_intent_result_locked(FakeRuntime.new(),a,pair.intent,pair.fallback,func(_r):pass,j)
	Gate.mutex.unlock()
	check(failed==ERR_CANT_OPEN,"scheduling exception detected")
	print("INSTALLER_0493 failures=",failures)
	quit(1 if failures else 0)

func dispatch(j:FakeJava,a:FakeActivity,plan:Dictionary,fail:Array[String],expected:Array[String],status:Error,inline:bool):
	results.clear()
	a.attempted.clear()
	a.fail_actions=fail
	a.inline=inline
	Gate.mutex.lock()
	var queued:=Gate.queue_intent_result_locked(FakeRuntime.new(),a,plan.intent,plan.fallback,func(r):results.append(r),j)
	Gate.mutex.unlock()
	check(queued==OK and results.is_empty(),"queue not announced as completed")
	var end:=Time.get_ticks_msec()+1500
	while results.is_empty() and Time.get_ticks_msec()<end:
		await process_frame
	check(results==[status] and a.attempted==expected,"actual dispatch callback once, attempts=%s result=%s"%[a.attempted,results])
