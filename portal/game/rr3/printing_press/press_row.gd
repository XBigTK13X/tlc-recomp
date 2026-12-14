class_name Rr3PressRow
extends RefCounted

enum Kind { EMPTY, TEXT, PICTURE, CONTINUATION }

var kind: Kind = Kind.EMPTY
var text = ""
var picture = -1
var left = 0
var owner = 0
