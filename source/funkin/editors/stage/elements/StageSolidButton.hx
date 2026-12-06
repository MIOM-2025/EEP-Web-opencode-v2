package funkin.editors.stage.elements;

// [web-exclude] 引用了 web 下被排除的编辑器类。
#if !web

import flixel.util.FlxColor;
import haxe.xml.Access;

class StageSolidButton extends StageSpriteButton {

	public function new(x:Float,y:Float, sprite:FunkinSprite, xml:Access) {
		super(x,y, sprite, xml);
		color = 0xFFD9FF50;
	}

	public override function onEdit() {
		// TODO: implement
	}
}
#end
