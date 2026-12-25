class_name TestGooseMinHeap extends RefCounted
## Tests for sim/min_heap.gd: is_empty, size, clear, push, peek_key, pop.

static func run(assert_fn: Callable) -> void:
	var h: MinHeap = MinHeap.new()

	# 1. A new heap is empty.
	assert_fn.call(h.is_empty(), "Min Heap: new heap is empty")

	# 2. A new heap has size 0.
	assert_fn.call(h.size() == 0, "Min Heap: new heap has size 0")

	# 3. peek_key() is INF on an empty heap.
	assert_fn.call(h.peek_key() == INF, "Min Heap: peek_key() is INF on empty heap")

	# 4. Push one item: not empty, size 1.
	h.push(5.0, "five")
	assert_fn.call(not h.is_empty(), "Min Heap: not empty after push")
	assert_fn.call(h.size() == 1, "Min Heap: size is 1 after one push")

	# 5. peek_key() returns the pushed key.
	assert_fn.call(h.peek_key() == 5.0, "Min Heap: peek_key() returns pushed key")

	# 6. pop() returns the pushed value and empties the heap.
	assert_fn.call(h.pop() == "five", "Min Heap: pop() returns pushed value")
	assert_fn.call(h.is_empty(), "Min Heap: empty after pop")

	# 7. Push multiple items, pop returns smallest key first.
	h.push(10.0, "ten")
	h.push(3.0, "three")
	h.push(7.0, "seven")
	assert_fn.call(h.pop() == "three", "Min Heap: pop returns smallest key first")
	assert_fn.call(h.pop() == "seven", "Min Heap: pop returns next smallest key")
	assert_fn.call(h.pop() == "ten", "Min Heap: pop returns largest key last")

	# 8. clear() empties the heap.
	h.push(1.0, "one")
	h.clear()
	assert_fn.call(h.is_empty(), "Min Heap: clear() empties the heap")
	assert_fn.call(h.size() == 0, "Min Heap: clear() sets size to 0")
