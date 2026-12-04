package funkin.editors.stage.elements;

// [web-exclude] HTML5 没有 sys 同步文件 API；该文件在 web 构建下整体排除。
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
