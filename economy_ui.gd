extends RefCounted
## Local HUD only. Costs, tool stats and progress come from the host's rules.
class DigRing extends Control:
	var fraction := 0.0
	func _draw():
		var center := size*0.5
		draw_arc(center,29,0,TAU,80,Color("10242ee0"),10,true)
		draw_arc(center,29,0,TAU,80,Color("789497"),5,true)
		draw_arc(center,29,-PI/2,TAU*fraction-PI/2,80,Color("ffca62"),6,true)

var ui
var economy
var ring: DigRing
var remaining: Label
var slots := []
var card: Panel
var heading: Label
var page_hint: Label
var music_page := false
var balance: Label
var rows := []
var footer: Label

func setup(owner):
	ui = owner
	economy = ui.game.economy
	for slot in 2:
		var panel = ui.panel(ui.hud,21 if slot==0 else -293,-89,272,69,ui.SLATE,slot,1)
		var mouse = ui.panel(panel,11,11,47,47,Color("2c505a"))
		ui.label(mouse,ui.game.inventory.button(slot),0,0,47,47,15,ui.MINT,true,1)
		var drop = ui.label(panel,"Q  Drop" if slot==0 else "E  Drop",188,8,71,24,14,ui.GOLD,true,2)
		slots.append({"panel":panel,"drop":drop,
			"title":ui.label(panel,"",68,7,132,25,15,ui.PAPER,true),
			"detail":ui.label(panel,"",68,33,196,26,14,ui.MINT)})
	ring = ui.rect(ui.hud,DigRing.new(),-40,-40,80,80,0.5,0.5)
	var caption = ui.panel(ring,-42,84,164,31,ui.SLATE)
	remaining = ui.label(caption,"",0,0,164,31,16,ui.PAPER,true,1)
	card = ui.panel(ui.hud,21,155,438,300,Color("102a35f5"))
	heading = ui.label(card,"",17,9,218,34,20,ui.GOLD,true)
	page_hint = ui.label(card,"",238,9,182,34,16,ui.MINT,true,2)
	balance = ui.label(card,"",18,42,408,24,15,ui.PAPER)
	ui.panel(card,17,75,404,2,Color("42616b"))
	for i in maxi(economy.GOODS.size(),economy.INSTRUMENTS.size()):
		var y:int = 83+30*i
		rows.append({
			"key":ui.label(card,"",18,y,26,27,16,ui.MINT,true),
			"name":ui.label(card,"",46,y,160,27,16,ui.PAPER,true),
			"cost":ui.label(card,"",191,y,230,27,14,ui.MINT,true,2)
		})
	footer = ui.label(card,"",18,0,406,26,14,ui.GOLD)
	ring.hide()
	card.hide()

func _slot(slot:int,p,focus:String,kind:String):
	var item:String = p.state.hands[slot]
	var view = slots[slot]
	var inv = ui.game.inventory
	view.drop.visible = item!=""
	view.title.text = inv.NAMES.get(item,"Empty hand")
	if item=="":
		view.detail.text = "Pick up a loose item"
		view.detail.add_theme_color_override("font_color",ui.MINT)
		return
	var action:String
	if item=="wrench":
		action = "Connect" if p.state.has("wiring") else "Fit / link"
	elif ui.game.workshops.accepts(kind,item):
		action = "Store" if kind=="bin" else "Load"
	elif item in ["uniform","mustache"]:
		action = "Put on"
	elif item=="greatcoat":
		action = "Team up"
	elif item=="dummy":
		action = "Set in yard"
	elif item=="periscope":
		action = "Plant below"
	elif item in economy.INSTRUMENTS:
		action = "Hold to play"
	elif item in ui.game.digging.TOOLS:
		action = "Hold %ss" % str(ui.game.digging.STATS[item].seconds)
	elif item in inv.PACKETS:
		action = "Send intel"
	elif item in ui.game.RECIPES:
		action = "Assemble"
	elif item in economy.PRICES and focus=="shop":
		action = "Sell $%d" % economy.PRICES[item]
	elif item=="bone":
		action = "Offer to dog"
	elif item in ui.game.workshops.DRINKS:
		action = "Drink"
	elif item=="gun":
		action = "Stun guard"
	elif item=="charge":
		action = "Throw"
	elif item=="demolition":
		action = "Plant" if ui.game.missions.mail.near(p) or ui.game.sabotage.targeted(p)!="" else "Find target"
	elif item=="component":
		action = "Craft"
	elif item in economy.PRICES:
		action = "Sell $%d" % economy.PRICES[item]
	else:
		action = "Ingredient"
	var risk:int = inv.risk(item)
	view.detail.text = "%s   /   %d%% base risk" % [action,risk]
	view.detail.add_theme_color_override("font_color",ui.HOT if risk>=50 else ui.MINT)

func update(p,focus:String,show_hatch:bool):
	var s = p.state
	var job:Dictionary = ui.game.workshops.current(p)
	var kind:String = job.get("kind","")
	var active:bool = ui.mode!="station" and not s.has("trick") and s.capture<=0 and s.jail<=0 and not ui.book.visible and not ui.intel_ui.brief.visible and not ui.emote_menu.visible
	for slot in 2:
		slots[slot].panel.visible = active
		if active:
			_slot(slot,p,focus,kind)
	var digging:bool = not s.excavation.is_empty()
	var lifting:bool = not s.fence.is_empty()
	if focus!="shop":
		music_page = false
	ring.visible = active and (digging or lifting)
	if ring.visible and lifting:
		card.hide()
		var move:Dictionary = s.fence
		ring.fraction = move.lift
		ring.queue_redraw()
		remaining.text = "LIFT   /   %.1fs" % [(1.0-move.lift)*ui.game.fence.LIFT_SECONDS]
		ui.prompt.text = "Hold F to lift   /   Release to cancel"
		ui.hint.text = "Keep an eye on the patrols."
		if move.lift>=1.0:
			ring.hide()
			ui.prompt.text = "Spotted! Back up!" if move.get("retreat",false) else "Slipping under…"
		return
	if ring.visible:
		var dig = s.excavation
		var seconds:float = ui.game.digging.STATS[dig.tool].seconds
		ring.fraction = clampf(dig.elapsed/seconds,0.0,1.0)
		ring.queue_redraw()
		remaining.text = "%s   /   %.1fs" % [dig.tool.to_upper(),maxf(0,seconds-dig.elapsed)]
		ui.prompt.text = "Hold %s to dig   /   Release to cancel" % ui.game.inventory.button(dig.slot)
	var pickup:int = ui.game.inventory.target(p) if active and not digging and s.task=="" else 0
	if pickup:
		var inv = ui.game.inventory
		var item:String = inv.drops[pickup].item
		var action := "F   Pick up" if inv.free_slot(p)>=0 else "Hands full"
		ui.prompt.text = "%s   /   %s   •   %d%% base risk" % [action,inv.NAMES[item],inv.risk(item)]
	var shop := focus=="shop"
	card.visible = active and not digging and not pickup and not show_hatch and shop and s.task=="" and s.emote==""
	if card.visible:
		_catalogue(p)

func toggle_catalogue(p):
	if card.visible:
		music_page = not music_page
		_catalogue(p)

func _row(i:int,key:String,title:String,cost:String,tint:Color):
	var row = rows[i]
	row.key.text = key
	row.name.text = title
	row.cost.text = cost
	row.cost.add_theme_color_override("font_color",tint)
	for node in row.values():
		node.show()

func _finish(count:int,line:String):
	for i in range(count,rows.size()):
		for node in rows[i].values():
			node.hide()
	footer.position.y = 89+30*count
	footer.text = line
	card.size.y = footer.position.y+38

func _catalogue(p):
	var b = ui.game.stock
	heading.text = "INSTRUMENTS" if music_page else "GENERAL STORE"
	page_hint.text = "M   General store" if music_page else "M   Instruments"
	var buy := "Buy with 1–%d"%economy.INSTRUMENTS.size() if music_page else "Buy"
	balance.text = "%s   /   $%d available"%[buy,b.cash]
	var count := 0
	var page:Dictionary = economy.INSTRUMENTS if music_page else economy.GOODS
	for item in page:
		var spec:Dictionary = page[item]
		if not spec.has("cash"):
			continue
		var cost:String = "$%d" % spec.cash
		var blocked:String = economy.blocked(p,item)
		var tint:Color = ui.MINT if b.cash>=spec.cash else ui.HOT
		if blocked!="":
			if blocked=="Shovel first":
				cost = blocked
			tint = ui.GOLD
		_row(count,str(spec.key),spec.get("title",economy.cargo_title(item)),cost,tint)
		count += 1
	var message := "Hold LMB or RMB to play   /   0% base risk" if music_page else "Click trade goods in hand to sell them here."
	if ui.game.inventory.free_slot(p)<0:
		message = "Hands full   /   Q drops left, E drops right."
	_finish(count,message)
