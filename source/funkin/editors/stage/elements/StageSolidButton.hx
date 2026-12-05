package funkin.editors.stage.elements;

// [web-exclude] 编辑器依赖 sys 同步文件 API / 引用被排除的编辑器类；web 构建整体排除。
#if !web

import funkin.editors.stage.elements.StageSpriteButton;
import funkin.editors.stage.StageEditor;
import flixel.util.FlxColor;
import haxe.xml.Access;

class StageSolidButton extends StageSpriteButton {

	public function new(x:Float,y:Float, sprite:FunkinSprite, xml:Access) {
		super(x,y, sprite, xml);
		color = 0xFFD9FF50;
		hasAdvancedEdit = false;
	}

	public override function onEdit() {
		if(!FlxG.keys.pressed.SHIFT) {
			FlxG.state.openSubState(new StageSpriteEditScreen(this, "layouts/stage/solidEditScreen"));
		} else {
			FlxG.state.openSubState(new StageXMLEditScreen(this.xml, updateInfo, "Solid"));
		}
	}
}
#end
