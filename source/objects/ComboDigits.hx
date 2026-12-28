package objects;

class ComboDigits
{
	var comboCommaGraphic:flixel.graphics.FlxGraphic;
	var comboCommaUI:String;
	public function makeGlyph(character:String, uiFolder:String):FlxSprite
	{
		if(character != ',') return new FlxSprite().loadGraphic(Paths.image(uiFolder + 'num' + character + PlayState.uiPostfix));
		var uiKey = uiFolder + PlayState.uiPostfix;
		if(comboCommaGraphic == null || comboCommaUI != uiKey)
		{
			comboCommaUI = uiKey;
			var custom = uiFolder + 'numComma' + PlayState.uiPostfix;
			if(Paths.fileExists('images/' + custom + '.png', IMAGE)) comboCommaGraphic = Paths.image(custom);
			else
			{
				var key = '__jasper_combo_comma/' + Mods.currentModDirectory + '/' + uiKey;
				comboCommaGraphic = Paths.currentTrackedAssets.get(key);
				if(comboCommaGraphic == null)
				{
					var reference = Paths.image(uiFolder + 'num0' + PlayState.uiPostfix);
					var w = reference.width; var h = reference.height;
					var bitmap = new openfl.display.BitmapData(w, h, true, 0);
					var shape = new openfl.display.Shape();
					var g = shape.graphics;
					g.lineStyle(PlayState.isPixelStage ? 1 : 8, 0x000000, 1, true, NORMAL, ROUND, ROUND);
					g.beginFill(0xFFFFFF);
					g.moveTo(w * 0.14, h * 0.64);
					g.lineTo(w * 0.42, h * 0.64);
					g.curveTo(w * 0.47, h * 0.64, w * 0.47, h * 0.70);
					g.lineTo(w * 0.47, h * 0.81);
					g.curveTo(w * 0.45, h * 0.90, w * 0.23, h * 0.95);
					g.lineTo(w * 0.13, h * 0.90);
					g.lineTo(w * 0.24, h * 0.80);
					g.lineTo(w * 0.14, h * 0.80);
					g.curveTo(w * 0.10, h * 0.80, w * 0.10, h * 0.75);
					g.lineTo(w * 0.10, h * 0.69);
					g.curveTo(w * 0.10, h * 0.64, w * 0.14, h * 0.64);
					g.endFill();
					bitmap.draw(shape);
					comboCommaGraphic = Paths.cacheBitmap(key, null, bitmap, false, key);
				}
			}
		}
		return new FlxSprite().loadGraphic(comboCommaGraphic);
	}

	public function new() {}
}
