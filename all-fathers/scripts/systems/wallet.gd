class_name Wallet
extends RefCounted
## Family money (1.1), shown on the home HUD. A placeholder until a real
## money system exists: nothing spends or earns yet.

static var rupiah: int = 1250000


## "Rp 1.250.000"
static func format(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return ("Rp -" if amount < 0 else "Rp ") + out
