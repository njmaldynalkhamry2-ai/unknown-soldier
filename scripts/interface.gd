extends CanvasLayer
const FONT=preload("res://assets/NotoSansArabic-Regular.ttf")
const BOLD=preload("res://assets/NotoSansArabic-Bold.ttf")
const Radar=preload("res://scripts/radar.gd")
const GOLD=Color("#e6bb72")
const PALE=Color("#e5e9e8")
const MUTED=Color("#b1bfbe")
var game:Node
var root:Control
var menu:Control
var hud:Control
var overlay:Control
var account:Control
var round_buttons:Array[Button]=[]
var account_info:Label
var menu_status:Label
var account_status:Label
var email_field:LineEdit
var pass_field:LineEdit
var login_button:Button
var register_button:Button
var logout_button:Button
var sync_button:Button
var start_button:Button
var round_label:Label
var remaining_label:Label
var timer_label:Label
var hp_bar:ProgressBar
var en_bar:ProgressBar
var hp_label:Label
var en_label:Label
var state_label:Label
var hit_label:Label
var result_title:Label
var result_info:Label
var result_action:Button
var result_secondary:Button
var cross:Control
var hurt_rect:ColorRect
var result_round:int=1
var mode:="menu"
var weather_select:OptionButton
var weapon_label:Label
var grenade_button:Button

func style(fill:Color,border:Color=Color(0,0,0,0),radius:int=7,width:int=1)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=border
	s.set_border_width_all(width);s.set_corner_radius_all(radius)
	s.content_margin_left=15;s.content_margin_right=15;s.content_margin_top=5;s.content_margin_bottom=5
	return s

func create_theme()->Theme:
	var t:=Theme.new();t.default_font=FONT;t.default_font_size=16
	t.set_color("font_color","Label",PALE)
	t.set_color("font_color","Button",PALE);t.set_color("font_hover_color","Button",Color.WHITE)
	t.set_color("font_pressed_color","Button",Color.WHITE);t.set_color("font_disabled_color","Button",Color("#687574"))
	t.set_color("font_color","LineEdit",PALE);t.set_color("font_placeholder_color","LineEdit",MUTED)
	t.set_stylebox("normal","Button",style(Color("#263336"),Color("#48595a"),7))
	t.set_stylebox("hover","Button",style(Color("#374a49"),GOLD,7))
	t.set_stylebox("pressed","Button",style(Color("#716044"),GOLD,7))
	t.set_stylebox("disabled","Button",style(Color("#202a2c"),Color("#343e3e"),7))
	t.set_stylebox("focus","Button",style(Color(0,0,0,0),GOLD,7,2))
	t.set_stylebox("normal","LineEdit",style(Color("#192427"),Color("#435354"),7))
	t.set_stylebox("focus","LineEdit",style(Color("#1b292c"),GOLD,7,2))
	t.set_constant("separation","VBoxContainer",8);t.set_constant("separation","HBoxContainer",8)
	return t

func _ready()->void:
	root=Control.new();root.name="Interface";root.theme=create_theme();add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	make_menu();make_hud();make_overlay();make_account()
	Accounts.progress_changed.connect(refresh)
	Accounts.auth_changed.connect(refresh)
	Accounts.status_changed.connect(update_status)
	refresh()
	show_menu()

func full(parent:Node)->Control:
	var c:=Control.new();parent.add_child(c);c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);c.mouse_filter=Control.MOUSE_FILTER_IGNORE;return c

func fill(parent:Node,color:Color)->ColorRect:
	var r:=ColorRect.new();r.color=color;parent.add_child(r);r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);r.mouse_filter=Control.MOUSE_FILTER_IGNORE;return r

func panel(parent:Node,rect:Rect2,fill_color:Color=Color(0.07,.10,.12,.92))->PanelContainer:
	var p:=PanelContainer.new();p.add_theme_stylebox_override("panel",style(fill_color,Color("#617171"),9))
	parent.add_child(p);p.position=rect.position;p.size=rect.size
	return p

func vbox(p:Node,gap:int=8)->VBoxContainer:
	var v:=VBoxContainer.new();v.add_theme_constant_override("separation",gap);p.add_child(v);return v

func hbox(p:Node,gap:int=8)->HBoxContainer:
	var h:=HBoxContainer.new();h.add_theme_constant_override("separation",gap);p.add_child(h);return h

func label(p:Node,s:String,size:int=16,color:Color=PALE,bold:=false,align:=HORIZONTAL_ALIGNMENT_RIGHT)->Label:
	var l:=Label.new();l.text=s;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color)
	if bold:l.add_theme_font_override("font",BOLD)
	l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(l);return l

func button(p:Node,s:String,call:Callable,primary:=false)->Button:
	var b:=Button.new();b.text=s;b.custom_minimum_size.y=36;b.pressed.connect(call)
	b.add_theme_font_override("font",BOLD);b.add_theme_font_size_override("font_size",14)
	if primary:
		b.add_theme_stylebox_override("normal",style(Color("#c39555"),Color("#ecd09b"),7))
		b.add_theme_stylebox_override("hover",style(Color("#d4a86b"),GOLD,7))
		b.add_theme_stylebox_override("pressed",style(Color("#98733c"),GOLD,7))
		b.add_theme_color_override("font_color",Color("#142023"))
	p.add_child(b);return b

func make_menu()->void:
	menu=full(root)
	fill(menu,Color(0.015,.025,.03,.26))
	var header:=panel(menu,Rect2(30,24,1220,77),Color(.08,.12,.14,.92))
	var hb:=hbox(header,18)
	var left:=vbox(hb,0);left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(left,"THE UNKNOWN SOLDIER",20,GOLD,true,HORIZONTAL_ALIGNMENT_LEFT)
	label(left,"CITY EDITION   /   V0.9",12,MUTED,false,HORIZONTAL_ALIGNMENT_LEFT)
	account_info=label(hb,"ضيف",15,PALE,true)
	label(hb,"نسخة الويب",13,MUTED)
	weather_select=OptionButton.new();weather_select.custom_minimum_size=Vector2(120,36);hb.add_child(weather_select)
	for item in ["مشمس","غروب","مطر","ليل"]:weather_select.add_item(item)
	weather_select.item_selected.connect(func(index:int):game.set_weather(index))
	# Keep the right-hand city/hero view visible; Arabic campaign controls on left.
	var card:=panel(menu,Rect2(34,119,424,570),Color(0.055,.088,.10,.94))
	var body:=vbox(card,3)
	label(body,"الجندي المجهول",29,GOLD,true)
	label(body,"حملة المدينة",19,PALE,true)
	label(body,"خمس جولات • منظور الشخص الثالث",14,MUTED)
	start_button=button(body,"ابدأ الجولة",func():game.start_round(int(Accounts.progress["unlocked"])),true)
	label(body,"اختر الجولة",15,PALE,true)
	for i in range(1,6):
		var n:=i
		var b:=button(body,"",func():game.start_round(n))
		b.custom_minimum_size.y=36
		round_buttons.append(b)
	var sep:=HSeparator.new();body.add_child(sep)
	var opts:=hbox(body,8)
	button(opts,"التحكم",show_controls).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(opts,"طريقة الحفظ",func():Accounts.status("التقدم محفوظ في هذا المتصفح عند توفر التخزين.")).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	menu_status=label(body,"",12,MUTED)
	menu_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_status.custom_minimum_size.y=28
	var foot:=label(menu,"مدينة خيالية • نماذج أصلية",13,Color("#e9e9d9"),true)
	foot.position=Vector2(940,666)

func make_hud()->void:
	hud=full(root)
	var top:=panel(hud,Rect2(28,22,328,95),Color(0.045,.07,.083,.87))
	var v:=vbox(top,1)
	round_label=label(v,"الجولة 1 / 5",16,GOLD,true)
	remaining_label=label(v,"15 / 15",29,PALE,true)
	timer_label=label(v,"00:00",12,MUTED)
	var vital:=panel(hud,Rect2(912,22,340,122),Color(0.045,.07,.083,.87))
	var vb:=vbox(vital,3)
	hp_label=label(vb,"الصحة 100",15,PALE,true)
	hp_bar=bar(vb,Color("#73bd9c"))
	en_label=label(vb,"الطاقة 100",15,PALE,true)
	en_bar=bar(vb,Color("#d6ad65"))
	var hint:=panel(hud,Rect2(27,633,600,60),Color(0.05,.075,.085,.83))
	var hv:=vbox(hint,0)
	label(hv,"WASD حركة   •   Shift ركض   •   C انحناء   •   Space قفز",13,PALE)
	label(hv,"فأرة: تصويب وإطلاق  |  Q / 1–4 تغيير السلاح  |  G قنبلة  |  Esc إيقاف",13,MUTED)
	var loadout:=panel(hud,Rect2(27,552,600,70),Color(.05,.075,.085,.87))
	var lv:=hbox(loadout,5)
	weapon_label=label(lv,"مسدس",15,GOLD,true)
	for i in range(4):
		var index:=i
		button(lv,["1 مسدس","2 رشاش","3 قناص","4 سكين"][i],func():game.hero.select_weapon(index)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grenade_button=button(lv,"G قنبلة ×3",func():game.throw_grenade())
	state_label=label(hud,"",13,PALE,true)
	state_label.position=Vector2(905,678)
	var radar_title:=label(hud,"الخريطة",13,GOLD,true,HORIZONTAL_ALIGNMENT_RIGHT)
	radar_title.position=Vector2(1175,445)
	var radar:=Radar.new();radar.game=game;radar.position=Vector2(1045,475);radar.size=Vector2(202,202);hud.add_child(radar)
	hurt_rect=fill(hud,Color(0.65,.055,.04,0.))
	cross=Control.new();hud.add_child(cross);cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER);cross.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# A compact four-segment reticle, not a real weapon sight.
	for r in [Rect2(-12,-1,7,2),Rect2(5,-1,7,2),Rect2(-1,-12,2,7),Rect2(-1,5,2,7),Rect2(-1,-1,2,2)]:
		var line:=ColorRect.new();line.color=Color(1.,1.,.9,.83);line.position=r.position;line.size=r.size;line.mouse_filter=Control.MOUSE_FILTER_IGNORE;cross.add_child(line)
	hit_label=label(hud,"",25,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	hit_label.position=Vector2(540,385);hit_label.size=Vector2(200,40)

func bar(p:Node,col:Color)->ProgressBar:
	var b:=ProgressBar.new();b.max_value=100.;b.value=100.;b.show_percentage=false;b.custom_minimum_size.y=9
	b.add_theme_stylebox_override("background",style(Color("#344344"),Color.TRANSPARENT,4,0))
	var s:=style(col,Color.TRANSPARENT,4,0);s.content_margin_top=0;s.content_margin_bottom=0;s.content_margin_left=0;s.content_margin_right=0
	b.add_theme_stylebox_override("fill",s);p.add_child(b);return b

func make_overlay()->void:
	overlay=full(root);overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	fill(overlay,Color(0.02,.035,.04,.76))
	var p:=panel(overlay,Rect2(398,190,484,332),Color(.08,.12,.14,.95))
	var v:=vbox(p,13)
	result_title=label(v,"",30,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	result_info=label(v,"",16,PALE,false,HORIZONTAL_ALIGNMENT_CENTER)
	result_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result_info.custom_minimum_size.y=82
	result_action=button(v,"",func():game.overlay_primary(),true)
	result_secondary=button(v,"",func():game.overlay_secondary())
	button(v,"القائمة الرئيسية",func():game.back_menu())
	overlay.hide()

func make_account()->void:
	account=full(root);account.mouse_filter=Control.MOUSE_FILTER_STOP;fill(account,Color(0.02,.035,.04,.78))
	var p:=panel(account,Rect2(380,100,520,520),Color(.09,.14,.16,.96))
	var v:=vbox(p,10)
	label(v,"حساب اللاعب",27,GOLD,true,HORIZONTAL_ALIGNMENT_CENTER)
	var info:=label(v,"خدمة محلية لحفظ تقدم الحساب على هذا الجهاز.",14,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	email_field=LineEdit.new();email_field.placeholder_text="البريد الإلكتروني";email_field.custom_minimum_size.y=47
	email_field.text_direction=Control.TEXT_DIRECTION_LTR;email_field.max_length=254;v.add_child(email_field)
	pass_field=LineEdit.new();pass_field.placeholder_text="كلمة المرور (8 أحرف على الأقل)";pass_field.secret=true
	pass_field.custom_minimum_size.y=47;pass_field.max_length=128;v.add_child(pass_field)
	login_button=button(v,"تسجيل الدخول",func():auth(false),true)
	register_button=button(v,"إنشاء حساب",func():auth(true))
	sync_button=button(v,"مزامنة التقدم",func():Accounts.sync_progress())
	logout_button=button(v,"تسجيل الخروج",func():Accounts.sign_out())
	account_status=label(v,"",13,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER)
	account_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;account_status.custom_minimum_size.y=52
	button(v,"رجوع",func():account.hide())
	account.hide()

func open_account()->void:
	Accounts.status("تسجيل الدخول غير متاح في إصدار الويب التجريبي.")

func auth(register:bool)->void:
	if Accounts.busy:return
	var pw:=pass_field.text
	pass_field.clear()
	Accounts.authenticate(email_field.text,pw,register)

func refresh()->void:
	if not is_instance_valid(start_button):return
	var unlocked:=int(Accounts.progress["unlocked"])
	var completed:Array=Accounts.progress["completed"]
	start_button.text="ابدأ الجولة %d"%unlocked
	for i in range(5):
		var n:=i+1
		var state_:String="✓ مكتملة" if completed.has(n) else ("متاحة" if n<=unlocked else "مغلقة")
		round_buttons[i].text="%s   ·   %d جنديًا   ·   الجولة %d"%[state_,15+i*10,n]
		round_buttons[i].disabled=n>unlocked
	account_info.text="ضيف • حفظ في المتصفح"
	var authed:=not Accounts.token.is_empty()
	email_field.visible=not authed;pass_field.visible=not authed;login_button.visible=not authed;register_button.visible=not authed
	logout_button.visible=authed;sync_button.visible=authed
	sync_button.disabled=not Accounts.pending
	if authed:account_status.text=Accounts.last_message
	menu_status.text=Accounts.last_message

func update_status(message:String)->void:
	if is_instance_valid(menu_status):menu_status.text=message
	if is_instance_valid(account_status):account_status.text=message
	if is_instance_valid(sync_button):sync_button.disabled=not Accounts.pending or Accounts.busy
	if mode=="result" and is_instance_valid(result_info) and game.last_won:
		result_info.text="تم إنهاء جميع الحراس الـ %d.\n%s"%[game.total,message]

func show_menu()->void:
	mode="menu";menu.show();hud.hide();overlay.hide();account.hide();refresh()

func show_game()->void:
	mode="game";menu.hide();hud.show();overlay.hide();account.hide()
	hit_label.text=""

func update_loadout(index:int,count:int)->void:
	if weapon_label:weapon_label.text=["مسدس","رشاش","قناص","سكين"][index]
	if grenade_button:grenade_button.text="G قنبلة ×%d"%count;grenade_button.disabled=count<=0

func update_hud(n:int,total:int,left:int,seconds:float,health:float,energy:float,sprinting:bool,crouching:bool)->void:
	update_loadout(game.hero.weapon_index,game.grenades)
	round_label.text="الجولة %d من 5"%n
	remaining_label.text="المتبقون  %d / %d"%[left,total]
	timer_label.text="%02d:%02d"%[int(seconds)/60,int(seconds)%60]
	hp_bar.value=health;en_bar.value=energy
	hp_label.text="الصحة  %d"%roundi(health);en_label.text="الطاقة  %d"%roundi(energy)
	state_label.text="الجندي المجهول   ·   "+("انحناء" if crouching else ("ركض" if sprinting else "وقوف"))

func impact(success:bool)->void:
	if success:
		hit_label.text="✦"
		var t:=create_tween();t.tween_interval(.28);t.tween_callback(func():hit_label.text="")
	else:
		hurt_rect.color.a=.24
		create_tween().tween_property(hurt_rect,"color:a",0.,.40)

func show_pause()->void:
	mode="pause";overlay.show()
	result_title.text="إيقاف مؤقت";result_info.text="استأنف الجولة أو أعد بدايتها.\nالتقدم يُحفظ بعد إكمال كل جولة."
	result_action.text="متابعة";result_secondary.text="إعادة الجولة";result_secondary.show()

func show_result(won:bool,n:int,total:int,t:float)->void:
	mode="result";overlay.show()
	result_round=n
	result_title.text="اكتملت الحملة!" if won and n==5 else ("تمت الجولة %d"%n if won else "انتهت المحاولة")
	result_info.text=("تم إنهاء جميع الحراس الـ %d خلال %02d:%02d.\n%s"%[total,int(t)/60,int(t)%60,Accounts.last_message]) if won else "يمكنك إعادة المحاولة من بداية الجولة."
	result_action.text="الجولة التالية" if won and n<5 else ("القائمة الرئيسية" if won else "إعادة المحاولة")
	result_secondary.text="إعادة الجولة";result_secondary.visible=won

func show_controls()->void:
	mode="controls";overlay.show()
	result_title.text="التحكم"
	result_info.text="WASD الحركة • الفأرة للكاميرا\nShift الركض • C الانحناء • Space القفز\nالأيسر إطلاق • الأيمن تقريب • Q أو 1–4 تغيير السلاح • G قنبلة • Esc توقف"
	result_action.text="رجوع";result_secondary.hide()
