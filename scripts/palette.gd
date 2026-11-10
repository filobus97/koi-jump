extends RefCounted
## The Koi Jump colour palette: ink-wash greys on warm paper, with red, gold
## and teal accents.
##
## Use from any script with:
##     const Palette := preload("res://scripts/palette.gd")
##
## Every placeholder shape in the game is drawn with these colours, so the whole
## look can be re-tuned here.

# Paper and ink
const PAPER := Color("efe6d2")
const PAPER_DARK := Color("d9cdb2")
const INK := Color("23211f")
const INK_SOFT := Color("4a4640")
const INK_WASH := Color(0.14, 0.13, 0.12, 0.35)
const MIST := Color("c9d6d2")

# Accents
const RED := Color("c8322b")
const RED_DEEP := Color("8f1d1a")
const GOLD := Color("d9a441")
const GOLD_LIGHT := Color("f2d27a")
const TEAL := Color("2f8f8a")
const TEAL_DEEP := Color("1f5f66")
const TEAL_LIGHT := Color("8fc9c2")

# Things
const WATER := Color("a9d4d0")
const KOI_WHITE := Color("f7f1e6")
const LEAF := Color("5f9a6a")
const LEAF_DARK := Color("3f7350")
const WOOD := Color("7a5a3c")
const WOOD_DARK := Color("563d27")
const ROCK := Color("6b6f6e")
const ROCK_DARK := Color("4b4f4e")
const ROCK_WET := Color("45575c")
const LOTUS_PINK := Color("e9a0a8")
