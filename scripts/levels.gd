class_name Levels
extends RefCounted
## Level data. Cells are (x, y) with y growing downward; face: 0=up 1=right 2=down 3=left.

const LIST: Array[Dictionary] = [
	{
		"name": "First steps",
		"start": Vector2(3, 5), "face": 0,
		"flag": Vector2(3, 2),
		"boxes": [],
		"coins": [Vector2(3, 3)],
		"best": 3,
		"unlock": 0,      # lifetime money earned needed to enter
		"coin_mult": 1,   # multiplies the value of every coin here
	},
	{
		"name": "Around the corner",
		"start": Vector2(1, 5), "face": 0,
		"flag": Vector2(4, 2),
		"boxes": [],
		"coins": [Vector2(2, 2)],
		"best": 6,
		"unlock": 20,      # lifetime money earned needed to enter
		"coin_mult": 2,   # multiplies the value of every coin here
	},
	{
		"name": "Crates in the way",
		"start": Vector2(1, 3), "face": 0,
		"flag": Vector2(5, 3),
		"boxes": [Vector2(3, 2), Vector2(3, 3), Vector2(3, 4)],
		"coins": [Vector2(3, 1)],
		"best": 8,
		"unlock": 80,      # lifetime money earned needed to enter
		"coin_mult": 4,   # multiplies the value of every coin here
	},
	{
		"name": "Cross the warehouse",
		"start": Vector2(0, 0), "face": 1,
		"flag": Vector2(6, 6),
		"boxes": [Vector2(0, 3), Vector2(2, 4), Vector2(2, 5), Vector2(2, 6), Vector2(4, 1)],
		"coins": [Vector2(3, 2)],
		"best": 12,
		"unlock": 250,      # lifetime money earned needed to enter
		"coin_mult": 8,   # multiplies the value of every coin here
	},
]
