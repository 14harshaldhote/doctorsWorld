class_name TouchScroll
extends RefCounted
## Makes every scrolling list in the game follow a finger.
##
## Godot's ScrollContainer only scrolls under a drag when the press reaches
## it. Buttons, cards (PanelContainer), coloured strips and rich text stop a
## press by default, so on an iPhone or iPad a list made of them would not
## move when the drag started on one of them, only on the gaps in between.
##
## watch() looks at every control as it joins the scene. Inside a scroll,
## a control that would stop the press lets it pass on to the list instead
## (it still gets its own taps; a drag past the dead zone cancels its press,
## so a scroll never counts as a tap). The outermost list then stops the
## press itself, so nothing behind it hears a tap meant for a button.
## Text boxes and other lists keep their own presses, and so does a plain
## slider (FingerSlider shares them with its list).
##
## Mark a control with set_meta(KEEP, true) to keep its press, and a list
## with set_meta(PASS_ON, true) to let presses go on past it.

const KEEP := &"touch_keep"
const PASS_ON := &"touch_pass"
## How far a finger moves before a press becomes a scroll, in design pixels.
const DEAD_ZONE := 10.0
## Controls that use a drag themselves.
const OWN_DRAG := ["Slider", "ScrollBar", "LineEdit", "TextEdit", "SpinBox", "ItemList", "Tree", "GraphEdit"]

static var _watching: WeakRef


## Starts looking after every control that joins tree (once per tree).
static func watch(tree: SceneTree) -> void:
	if _watching != null and _watching.get_ref() == tree:
		return
	_watching = weakref(tree)
	tree.node_added.connect(_on_added)
	prepare(tree.root)


## Sets up node and everything under it now (for scenes built before
## watch(), and for tests).
static func prepare(node: Node) -> void:
	if node is Control:
		fix(node as Control)
	for child in node.find_children("*", "Control", true, false):
		fix(child as Control)


static func _on_added(node: Node) -> void:
	if node is Control:
		# After the code that made it has finished setting it up.
		_fix_later.call_deferred(weakref(node))


static func _fix_later(ref: WeakRef) -> void:
	var control := ref.get_ref() as Control
	if control != null and control.is_inside_tree():
		fix(control)


## Fixes one control: a list gets its dead zone (and, if outermost, stops
## presses); a control inside a list lets presses through to it.
static func fix(control: Control) -> void:
	if control is ScrollContainer:
		var scroll := control as ScrollContainer
		scroll.scroll_deadzone = int(UiKit.px(DEAD_ZONE))
		if list_of(scroll) == null and not scroll.has_meta(PASS_ON):
			scroll.mouse_filter = Control.MOUSE_FILTER_STOP
		return
	if control.mouse_filter != Control.MOUSE_FILTER_STOP or control.has_meta(KEEP) or _drags_itself(control):
		return
	if list_of(control) != null:
		control.mouse_filter = Control.MOUSE_FILTER_PASS


## The nearest scrolling list control sits in, or null.
static func list_of(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null:
		if node is ScrollContainer:
			return node as ScrollContainer
		if node is CanvasLayer or node is Window or (node is CanvasItem and (node as CanvasItem).top_level):
			return null
		node = node.get_parent()
	return null


## True for controls that would stop a drag from reaching their list.
static func blocks_drag(control: Control) -> bool:
	return control.mouse_filter == Control.MOUSE_FILTER_STOP and list_of(control) != null \
		and not control.has_meta(KEEP) and not _drags_itself(control)


static func _drags_itself(control: Control) -> bool:
	if control is FingerSlider:
		return false
	for kind: String in OWN_DRAG:
		if control.is_class(kind):
			return true
	return false
