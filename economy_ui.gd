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
	heading = ui.label(card,"",17,9,408,34,20,ui.GOLD,true)
	balance = ui.label(card,"",18,42,408,24,15,ui.PAPER)
	ui.panel(card,17,75,404,2,Color("42616b"))
	for i in economy.GOODS.size():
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
	if item in ui.game.digging.TOOLS:
		action = "Hold %ss" % str(ui.game.digging.STATS[item].seconds)
	elif item in inv.PACKETS:
		action = "Send intel"
	elif item in ui.game.RECIPES:
		action = "Assemble"
	elif item in economy.PRICES and focus=="shop":
		action = "Sell $%d" % economy.PRICES[item]
	elif ui.game.workshops.accepts(kind,item):
		action = "Load"
	elif item=="bone":
		action = "Offer to dog"
	elif item in ui.game.workshops.DRINKS:
		action = "Drink"
	elif item=="gun":
		action = "Stun guard"
	elif item=="charge":
		action = "Throw"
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
	var active:bool = s.capture<=0 and s.jail<=0 and not ui.book.visible and not ui.intel_ui.brief.visible and not ui.emote_menu.visible
	for slot in 2:
		slots[slot].panel.visible = active
		if active:
			_slot(slot,p,focus,kind)
	var digging:bool = not s.excavation.is_empty()
	ring.visible = active and digging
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
	var station := shop or kind in ["bench","still","gunpress","bonepress","spa","chemist"]
	card.visible = active and not digging and not pickup and not show_hatch and station and s.task=="" and s.emote==""
	if card.visible:
		for row in rows:
			for node in row.values():
				node.hide()
		if shop or kind=="bench":
			_catalogue(p,shop)
		else:
			_recipes(p,job)

func _row(i:int,key:String,title:String,cost:String,tint:Color):
	var row = rows[i]
	row.key.text = key
	row.name.text = title
	row.cost.text = cost
	row.cost.add_theme_color_override("font_color",tint)
	for node in row.values():
		node.show()

func _finish(count:int,line:String):
	footer.position.y = 89+30*count
	footer.text = line
	card.size.y = footer.position.y+38

func _catalogue(p,shop:bool):
	var b = ui.game.stock
	heading.text = "GENERAL STORE" if shop else "WORKBENCH"
	balance.text = ("Buy   /   $%d available" % b.cash) if shop else ("Craft   /   %d wood   •   %d scrap   •   %s" % [b.wood,b.scrap,ui._count(p.state.hands.count("component"),"component")])
	var count := 0
	for item in economy.GOODS:
		if not economy.offered(item,shop):
			continue
		var spec = economy.GOODS[item]
		var cost:String = "$%d" % spec.cash if shop else economy.material_cost(spec)
		var blocked:String = economy.blocked(p,item)
		var tint:Color = ui.MINT if economy.affordable(item,shop) else ui.HOT
		if blocked!="":
			if blocked=="Shovel first":
				cost = blocked
			tint = ui.GOLD
		_row(count,str(spec.key),spec.title,cost,tint)
		count += 1
	var message := "Click a held item to sell it here." if shop else "Click a kit in an empty braced room to install it."
	if ui.game.inventory.free_slot(p)<0:
		message = "Hands full   /   Click to sell or Q and E to drop." if shop else "Hands full   /   Free a hand or use a component."
	_finish(count,message)

func _recipes(p,job:Dictionary):
	var game = ui.game
	var names = game.inventory.NAMES
	var spec = game.RECIPES[job.kind]
	heading.text = spec.title.to_upper()
	balance.text = "Batch time   /   %ds     •     F to collect" % spec.time
	var count := 1
	var note := ""
	match job.kind:
		"still":
			count = 0
			for source in game.workshops.BREWS:
				var drink:String = game.workshops.BREWS[source]
				var active:bool = source in p.state.hands
				_row(count,"›" if active else "",names[source],"%s    $%d" % [names[drink],economy.PRICES[drink]],ui.MINT if active else ui.PAPER)
				count += 1
			note = "Gather in the woods, on farms or in the back office."
		"gunpress":
			_row(0,"","%d scrap"%spec.scrap,"Pop gun    $%d"%economy.PRICES.gun,ui.MINT if game.stock.scrap>=spec.scrap else ui.HOT)
			note = "Aim at a guard to stun, or sell at the west store."
		"bonepress":
			_row(0,"",spec.cost,"1 bone",ui.MINT)
			note = "Use rations or any ingredient from the still."
		"chemist":
			_row(0,"",spec.cost,"1 distraction charge",ui.MINT)
			note = "Hold both ingredients. Nut juice has no alcohol."
		"spa":
			balance.text = "Hot soak   /   %ds     •     Bring your friends" % spec.time
			_row(0,"","Hiccups   %ds" % ceili(p.state.drunk),"Personal heat   %d%%" % p.state.heat,ui.MINT)
			note = "Stay near the pool. Wanted notices still stand."
	_finish(count,note)
