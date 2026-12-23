extends RefCounted

const INITIAL_MONEY = 20
const HAND_SIZE = 5

var money := INITIAL_MONEY
var bet := 0
var hand: Array = []
var die_ids: Array
var first_die: int

func _init(index: int):
	first_die = index * HAND_SIZE
	reset_hand()

func reset_match():
	money = INITIAL_MONEY
	bet = 0

func reset_hand():
	hand = []
	die_ids = range(first_die, first_die + HAND_SIZE)

func record(indices: Array, values: Array):
	if hand.is_empty():
		hand.resize(HAND_SIZE)
		hand.fill(0)
	for i in indices.size():
		hand[indices[i]] = values[i]
	# Sort values and identities together, keeping ties in their original order.
	var order = range(HAND_SIZE)
	order.sort_custom(func(a, b): return a < b if hand[a] == hand[b] else hand[a] < hand[b])
	die_ids = order.map(func(i): return die_ids[i])
	hand = order.map(func(i): return hand[i])
