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
var tool: Label
var cargo: Label
var card: Panel
var heading: Label
var balance: Label
var rows := {}

func setup(owner):
	ui = owner
	economy = ui.game.economy
	tool = ui.label(ui.panel(ui.hud,21,101,322,28),"",15,0,294,28,14,ui.MINT,true)
	cargo = ui.label(ui.panel(ui.hud,21,164,322,35),"",15,0,295,35,15,ui.GOLD,true)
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
	cargo.get_parent().hide()

func update(p,focus:String,show_hatch:bool):
	var s = p.state
	var b = ui.game.stock
	var ready:bool = s.capture<=0 and s.jail<=0
	tool.get_parent().visible = ready and not ui.book.visible and not ui.intel_ui.brief.visible
	var stats = ui.game.digging.STATS[s.tool]
	var switch := "  •  T Switch" if b.tool!="spoon" else ""
	tool.text = "%s  %ss  •  %d%% attention%s" % [s.tool.to_upper(),str(stats.seconds),stats.attention,switch]
	var active:bool = ready and not ui.book.visible and not ui.intel_ui.brief.visible and not ui.emote_menu.visible
	var digging:bool = not s.excavation.is_empty()
	ring.visible = active and digging
	if ring.visible:
		ring.fraction = clampf(s.excavation.elapsed/stats.seconds,0.0,1.0)
		ring.queue_redraw()
		remaining.text = "%s   /   %.1fs" % [s.tool.to_upper(),maxf(0,stats.seconds-s.excavation.elapsed)]
		ui.prompt.text = "Hold left mouse to dig   /   Release to cancel"
	cargo.get_parent().visible = active and s.cargo!=""
	if cargo.get_parent().visible:
		var target:String = "West store" if s.cargo in economy.SOURCES else "Fit with "+str(economy.GOODS[s.cargo].key)
		cargo.text = "%s   /   %s" % [economy.cargo_title(s.cargo),target]
	var station:String = economy.station(p,focus)
	card.visible = active and not digging and not show_hatch and station!="" and s.task=="" and s.emote==""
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
		var sell:bool = item=="wood" and p.state.cargo in economy.SOURCES
		var show_row:bool = shop or spec.has("scrap")
		for node in row.values():
			node.visible = show_row
		if not show_row:
			continue
		count += 1
		row.name.text = "Sell cargo" if sell else spec.title
		var blocked:String = economy.blocked(p,item)
		var cost := "$%d" % spec.cash if shop else "%d wood   %d scrap" % [spec.wood,spec.scrap]
		if sell:
			cost = "+$%d" % economy.SOURCES[p.state.cargo].price
		if blocked=="Cargo full" and shop:
			row.cost.text = cost+"  •  Full"
		else:
			row.cost.text = blocked if blocked!="" else cost
		var tint:Color = ui.MINT if sell or economy.affordable(item,shop) else ui.HOT
		if blocked!="":
			tint = ui.GOLD
		row.cost.add_theme_color_override("font_color",tint)
	card.size.y = 96+31*count
