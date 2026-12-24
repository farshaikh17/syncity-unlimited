class_name TestGooseMinHeap extends RefCounted
## Tests for sim/min_heap.gd: is_empty(), size(), clear(), push(), peek_key(), pop().

static func run(assert_fn: Callable) -> void:
	var h: MinHeap = MinHeap.new()

	# 1. New heap is empty
	assert_fn.call(h.is_empty() == true, "MinHeap: new heap is empty")

	# 2. New heap size is 0
	assert_fn.call(h.size() == 0, "MinHeap: new heap size is 0")

	# 3. push() adds elements, size increases
	h.push(5.0, "five")
	assert_fn.call(h.size() == 1, "MinHeap: size is 1 after one push")
	h.push(3.0, "three")
	h.push(7.0, "seven")
	assert_fn.call(h.size() == 3, "MinHeap: size is 3 after three pushes")

	# 4. peek_key() returns the minimum key
	assert_fn.call(h.peek_key() == 3.0, "MinHeap: peek_key() returns minimum key 3.0")

	# 5. pop() returns values in key order (min first)
	assert_fn.call(h.pop() == "three", "MinHeap: pop() returns 'three' first (key 3.0)")
	assert_fn.call(h.pop() == "five", "MinHeap: pop() returns 'five' next (key 5.0)")
	assert_fn.call(h.pop() == "seven", "MinHeap: pop() returns 'seven' last (key 7.0)")

	# 6. Heap is empty after popping all
	assert_fn.call(h.is_empty() == true, "MinHeap: heap is empty after popping all")
	assert_fn.call(h.size() == 0, "MinHeap: size is 0 after popping all")

	# 7. clear() resets the heap
	h.push(1.0, "one")
	h.push(2.0, "two")
	h.clear()
	assert_fn.call(h.is_empty() == true, "MinHeap: clear() makes heap empty")
	assert_fn.call(h.size() == 0, "MinHeap: size is 0 after clear()")

