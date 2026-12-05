package funkin.options.type;

// [web-exclude] 官方新增功能，依赖本项目 libs.xml 未引入的库 / web 下用不到；仅 web 构建排除，文件保留。
#if !web

import flixel.util.FlxColor;

/**
 * Option type that has a folder button, and is yellow.
 * - its kinda useless but if NewOption exists then so can this
**/
class FolderOption extends TextOption {
	public var iconSpr:FlxSprite;

	public function new(name:String, desc:String, callback:Void->Void) {
		super(name, desc, callback);

		__text.color = editorFlashColor = 0xFFFFAA44;
		__text.x = 100;

		iconSpr = new FlxSprite().loadGraphic(Paths.image("editors/folder"));
		iconSpr.setPosition(90 - iconSpr.width, (__text.height - iconSpr.height) / 2);
		iconSpr.scale.set(1.4, 1.4);
		iconSpr.updateHitbox();
		iconSpr.offset.set(15, -15);
		add(iconSpr);
	}
}
#end
