class_name RrkScreen
extends TlcShellScreen

var module: RrkModule = null

func session() -> RrkSession:
	return module.session

func words() -> RrkWords:
	return module.words()
