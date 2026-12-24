class_name TestMinHeap
extends RefCounted
## Tests for the small queue used by route finding (sim/min_heap.gd).

static func run(assert_fn: Callable) -> void:
	var h: MinHeap = MinHeap.new()
	assert_fn.call(h.is_empty(), "Heap: a new heap is empty")
	assert_fn.call(h.size() == 0, "Heap: a new heap has size 0")
	assert_fn.call(h.peek_key() == INF, "Heap: peek_key() is INF on an empty heap")

	# Push keys out of order; popping gives smallest key first.
	h.push(5.0, "five")
	h.push(1.0, "one")
	h.push(4.0, "four")
	h.push(2.0, "two")
	h.push(3.0, "three")
	assert_fn.call(not h.is_empty() and h.size() == 5, "Heap: size grows with pushes")
	var order: PackedStringArray = []
	while not h.is_empty():
		order.append(h.pop() as String)
	assert_fn.call(order == PackedStringArray(["one", "two", "three", "four", "five"]), "Heap: pop returns smallest key first")

	# Equal keys all come out.
	h.push(7.0, "a")
	h.push(7.0, "b")
	h.push(7.0, "c")
	var equals: PackedStringArray = []
	while not h.is_empty():
		equals.append(h.pop() as String)
	assert_fn.call(equals.size() == 3, "Heap: equal keys all come out")

	# clear() empties it.
	h.push(9.0, "nine")
	h.clear()
	assert_fn.call(h.is_empty() and h.size() == 0 and h.peek_key() == INF, "Heap: clear() empties it")

	# push and pop mixed still gives the right order.
	h.push(10.0, "ten")
	h.push(1.0, "one")
	assert_fn.call(h.pop() as String == "one", "Heap: mixed push/pop gives the smallest first")
	h.push(0.0, "zero")
	assert_fn.call(h.pop() as String == "zero", "Heap: mixed push/pop gives the smallest first after a late push")
	assert_fn.call(h.pop() as String == "ten", "Heap: mixed push/pop finishes in order")
	assert_fn.call(h.is_empty(), "Heap: empty after all pops")
