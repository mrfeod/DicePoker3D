extends RefCounted
const NAMES = ["Pure", "One Pair", "Two Pair", "Three of a Kind", "Straight", "Full House", "Four of a Kind", "Poker"]
static func score(hand: Array) -> Vector2i:
	var a = hand.duplicate()
	a.sort()
	var groups = []
	for n in range(1,7):
		if a.count(n)>0:
			groups.append(Vector2i(a.count(n),n))
	groups.sort_custom(func(x,y): return x.x > y.x or (x.x == y.x and x.y > y.y))
	var g = groups[0]
	if g.x == 5: return Vector2i(7,g.y)
	if g.x == 4: return Vector2i(6,g.y)
	if g.x == 3 and groups[1].x == 2: return Vector2i(5,g.y+groups[1].y)
	if groups.size() == 5 and a[4]-a[0] == 4: return Vector2i(4,a[0])
	if g.x == 3: return Vector2i(3,g.y)
	if g.x == 2 and groups[1].x == 2: return Vector2i(2,g.y+groups[1].y)
	if g.x == 2: return Vector2i(1,g.y)
	return Vector2i(0,a.reduce(func(acc,n): return acc+n,0))
static func ai_swap(hand: Array, money: int) -> Array:
	var s = score(hand)
	if s.x in [7,5,4]: return []
	var result = []
	for i in range(5):
		if hand.count(hand[i]) == 1: result.append(i)
	if result.size() > money: return []
	return result
