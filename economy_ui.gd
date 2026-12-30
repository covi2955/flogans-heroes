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
var rows := {}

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
	card = ui.panel(ui.hud,21,208,372,300,Color("102a35f5"))
	heading = ui.label(card,"",17,9,342,34,20,ui.GOLD,true)
	balance = ui.label(card,"",18,42,342,24,15,ui.PAPER)
	ui.panel(card,17,75,338,2,Color("42616b"))
	for item in economy.GOODS:
		var spec = economy.GOODS[item]
		var y := 84+31*rows.size()
		rows[item] = {
			"key":ui.label(card,str(spec.key),18,y,26,28,16,ui.MINT,true),
			"name":ui.label(card,spec.title,46,y,158,28,16,ui.PAPER,true),
			"cost":ui.label(card,"",202,y,152,28,15,ui.MINT,true,2)
		}
	ring.hide()
	card.hide()


func _slot(slot:int,p):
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
	elif item=="bone":
		action = "Offer to dog"
	elif item=="bottle":
		action = "Drink"
	else:
		action = "Sell $%d" % economy.SOURCES[item].price
	var risk:int = inv.risk(item)
	view.detail.text = "%s   /   %d%% base risk" % [action,risk]
	view.detail.add_theme_color_override("font_color",ui.HOT if risk>=50 else ui.MINT)

func update(p,focus:String,show_hatch:bool):
	var s = p.state
	var active:bool = s.capture<=0 and s.jail<=0 and not ui.book.visible and not ui.intel_ui.brief.visible and not ui.emote_menu.visible
	for slot in 2:
		slots[slot].panel.visible = active
		if active:
			_slot(slot,p)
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
	var station:String = economy.station(p,focus)
	card.visible = active and not digging and not pickup and not show_hatch and station!="" and s.task=="" and s.emote==""
	if card.visible:
		_catalogue(p,station=="shop")

func _catalogue(p,shop:bool):
	var b = ui.game.stock
	heading.text = "GENERAL STORE" if shop else "WORKBENCH"
	balance.text = ("Buy   /   $%d available" % b.cash) if shop else ("Craft   /   %d wood   •   %d scrap" % [b.wood,b.scrap])
	var count := 0
	for item in rows:
		var spec = economy.GOODS[item]
		var row = rows[item]
		var show_row:bool = shop or spec.has("scrap")
		for node in row.values():
			node.visible = show_row
		if not show_row:
			continue
		count += 1
		row.name.text = spec.title
		var blocked:String = economy.blocked(p,item)
		var cost := "$%d" % spec.cash if shop else "%d wood   %d scrap" % [spec.wood,spec.scrap]
		if blocked=="Hands full" and shop:
			row.cost.text = cost+"  •  Full"
		else:
			row.cost.text = blocked if blocked!="" else cost
		var tint:Color = ui.MINT if economy.affordable(item,shop) else ui.HOT
		if blocked!="":
			tint = ui.GOLD
		row.cost.add_theme_color_override("font_color",tint)
	card.size.y = 96+31*count
