extends GutTest
## Stacked, timed buffs.

var b: Buffs


func before_each() -> void:
	b = Buffs.new()


func test_add_stacks_up_to_the_cap() -> void:
	assert_eq(b.add(&"x", 3, 5.0), 1)
	assert_eq(b.add(&"x", 3, 5.0, 5), 3)
	assert_true(b.has(&"x"))
	assert_false(b.has(&"y"))


func test_adding_resets_the_timer() -> void:
	b.add(&"x", 3, 5.0)
	b.step(4.0)
	assert_almost_eq(b.fraction(&"x"), 0.2, 0.001)
	b.add(&"x", 3, 5.0)
	assert_eq(b.fraction(&"x"), 1.0)


func test_all_stacks_end_together() -> void:
	b.add(&"x", 3, 5.0, 3)
	b.step(4.99)
	assert_eq(b.stacks(&"x"), 3)
	b.step(0.02)
	assert_eq(b.stacks(&"x"), 0)
	assert_eq(b.ids(), [] as Array[StringName])


func test_consume_uses_stacks_and_ends_with_the_last() -> void:
	b.add(&"x", 50, 5.0, 30)
	assert_eq(b.consume(&"x", 12), 12)
	assert_eq(b.stacks(&"x"), 18)
	assert_eq(b.consume(&"x", 40), 18, "only what is there")
	assert_false(b.has(&"x"))
	assert_eq(b.consume(&"x"), 0)


func test_ids_in_the_order_added_and_clear() -> void:
	b.add(&"a", 1, 1.0)
	b.add(&"b", 1, 1.0)
	assert_eq(b.ids(), [&"a", &"b"] as Array[StringName])
	b.clear()
	assert_true(b.ids().is_empty())
