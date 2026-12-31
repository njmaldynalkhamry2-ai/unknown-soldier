extends Node
signal status_changed(message:String)
signal progress_changed
signal auth_changed
const GUEST_FILE="user://guest_progress_v06.json"
var progress:Dictionary={"unlocked":1,"completed":[],"best":{}}
var email:=""
var token:=""
var pending:=false
var busy:=false
var last_message:="وضع الضيف — حفظ في هذا المتصفح عند توفر التخزين"

func _ready()->void:
	load_guest()

func status(s:String)->void:
	last_message=s;status_changed.emit(s)

func load_guest()->void:
	progress={"unlocked":1,"completed":[],"best":{}}
	if FileAccess.file_exists(GUEST_FILE):
		var f:=FileAccess.open(GUEST_FILE,FileAccess.READ)
		if f:
			var d=JSON.parse_string(f.get_as_text())
			if d is Dictionary:progress=normalize(d)
	progress_changed.emit()

func normalize(d:Dictionary)->Dictionary:
	var done:Array=[]
	var src=d.get("completed",[])
	if src is Array:
		for i in range(1,6):
			if not src.has(i) and not src.has(float(i)):break
			done.append(i)
	var best:Dictionary={}
	var old=d.get("best",{})
	if old is Dictionary:
		for i in done:
			if old.has(str(i)):best[str(i)]=clampf(float(old[str(i)]),0.,86400.)
	return {"unlocked":mini(5,done.size()+1),"completed":done,"best":best}

func save_guest()->void:
	var f:=FileAccess.open(GUEST_FILE,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(progress));status("تم حفظ تقدم الضيف محليًا في المتصفح")
	else:status("تعذر حفظ التقدم على هذا الجهاز")

func merge(a:Dictionary,b:Dictionary)->Dictionary:
	var complete:Array=a["completed"].duplicate()
	for i in b["completed"]:
		if not complete.has(i):complete.append(i)
	complete.sort()
	var best:Dictionary=a["best"].duplicate()
	for k in b["best"]:
		best[k]=minf(float(best.get(k,b["best"][k])),float(b["best"][k]))
	return normalize({"completed":complete,"best":best})

func cache_path()->String:
	return "user://pending_"+email.sha256_text()+".json"

func save_account_cache()->void:
	if email.is_empty():return
	var f:=FileAccess.open(cache_path(),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(progress))

func local_account_cache()->Dictionary:
	if not email.is_empty() and FileAccess.file_exists(cache_path()):
		var f:=FileAccess.open(cache_path(),FileAccess.READ)
		if f:
			var d=JSON.parse_string(f.get_as_text())
			if d is Dictionary:return normalize(d)
	return {"unlocked":1,"completed":[],"best":{}}

func complete_round(n:int,seconds:float)->void:
	if n<1 or n>5 or n>int(progress["unlocked"]):return
	var done:Array=progress["completed"]
	if not done.has(n):done.append(n)
	done.sort()
	progress["unlocked"]=mini(5,done.size()+1)
	var key:=str(n)
	progress["best"][key]=minf(float(progress["best"].get(key,seconds)),seconds)
	progress_changed.emit()
	if token.is_empty():save_guest()
	else:
		save_account_cache();pending=true;sync_progress()

func request_json(_path:String,_body:Dictionary,_authenticated:bool=false)->Dictionary:
	return {"code":0,"body":{"error":"web_guest_only"}}

func auth_message(result:Dictionary)->String:
	var er:String=result["body"].get("error","connection")
	match er:
		"credentials_format":return "أدخل بريدًا صالحًا وكلمة مرور من 8 إلى 128 حرفًا."
		"invalid_login":return "البريد أو كلمة المرور غير صحيحة."
		"account_exists":return "هذا البريد مسجل؛ استخدم تسجيل الدخول."
		"rate_limit":return "محاولات كثيرة. انتظر دقيقة ثم حاول مجددًا."
		"session":return "انتهت الجلسة. سجّل الدخول مجددًا."
		"busy":return "انتظر انتهاء الطلب الجاري."
		_:return "تسجيل الدخول غير متاح في إصدار الويب التجريبي."

func authenticate(address:String,password:String,register:bool)->void:
	if busy:return
	if address.strip_edges().is_empty() or password.length()<8:
		status("أدخل البريد الإلكتروني وكلمة مرور من 8 أحرف على الأقل.");return
	status("جارٍ الاتصال بخدمة الحسابات…")
	var result:=await request_json("/register" if register else "/login",{"email":address,"password":password})
	if result["code"]==200:
		token=result["body"].get("token","");email=result["body"].get("email","")
		var server_progress:=normalize(result["body"].get("progress",{}))
		progress=merge(server_progress,local_account_cache())
		pending=JSON.stringify(progress)!=JSON.stringify(server_progress)
		save_account_cache()
		progress_changed.emit();auth_changed.emit()
		status("تم الدخول — تقدم مستقل لهذا الحساب")
		if pending:call_deferred("sync_progress")
	else:status(auth_message(result))

func sync_progress()->void:
	if token.is_empty() or busy or not pending:return
	var snapshot:=progress.duplicate(true)
	var current_token:=token
	status("جارٍ حفظ تقدم الحساب…")
	var res:=await request_json("/progress",{"progress":snapshot},true)
	if token!=current_token:return
	if res["code"]==200:
		var server_progress:=normalize(res["body"].get("progress",{}))
		# Don't lose a round cleared while the request was in flight.
		progress=merge(progress,server_progress)
		save_account_cache()
		pending=JSON.stringify(progress)!=JSON.stringify(server_progress)
		progress_changed.emit()
		status("تم حفظ تقدم الحساب" if not pending else "توجد تغييرات بانتظار المزامنة")
		if pending:call_deferred("sync_progress")
	else:
		pending=true
		status(auth_message(res)+" — التقدم بانتظار المزامنة.")

func sign_out()->void:
	if busy:status("انتظر اكتمال الطلب الجاري.");return
	var local_pending:=pending
	if pending:save_account_cache()
	if not token.is_empty():
		await request_json("/logout",{},true)
	token="";email="";pending=false;load_guest();auth_changed.emit()
	status("تم الخروج. تقدم الحساب محفوظ مؤقتًا على الجهاز وسيُزامن عند الدخول." if local_pending else "تم تسجيل الخروج — وضع الضيف")
