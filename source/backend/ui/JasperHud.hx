package backend.ui;

import backend.NumberFormat;
import flixel.util.FlxSpriteUtil;

/** Jasper's compact score panel, with a separate visible overheal reserve. */
class JasperHud extends FlxSpriteGroup
{
	public var panelY(default, null):Float;
	var score:FlxText;
	var combo:FlxText;
	var misses:FlxText;
	var accuracy:FlxText;
	var healthText:FlxText;
	var healthFill:FlxSprite;
	var reserveFill:FlxSprite;
	public function new(down:Bool)
	{
		super();
		panelY = down ? 18 : FlxG.initialHeight - 146;
		var panel = new FlxSprite(224, panelY).makeGraphic(832, 128, FlxColor.TRANSPARENT, true);
		FlxSpriteUtil.drawRoundRect(panel, 0, 0, 832, 128, 22, 22, 0xE5161625);
		add(panel);
		bar(248, panelY + 16, 40, 3, 0xFF3AE3F5);
		label(298, panelY + 10, 500, 'JASPER', 14, 0xFF9BA4C4);
		label(248, panelY + 34, 230, 'SCORE', 12, 0xFF9BA4C4);
		label(490, panelY + 34, 160, 'COMBO', 12, 0xFF9BA4C4);
		label(660, panelY + 34, 140, 'MISSES', 12, 0xFF9BA4C4);
		label(818, panelY + 34, 214, 'ACCURACY', 12, 0xFF9BA4C4);
		score = label(248, panelY + 48, 230, '0', 24);
		combo = label(490, panelY + 48, 160, '0', 24, 0xFF3AE3F5);
		misses = label(660, panelY + 48, 140, '0', 24);
		accuracy = label(818, panelY + 48, 214, 'N/A', 24);
		bar(248, panelY + 86, 784, 10, 0xFF333347);
		healthFill = bar(248, panelY + 86, 784, 10, 0xFF3AE3F5);
		bar(248, panelY + 102, 520, 4, 0xFF333347);
		reserveFill = bar(248, panelY + 102, 520, 4, 0xFFA48AFF);
		healthText = label(776, panelY + 98, 256, 'HEALTH 50%', 14, 0xFFCCD2E8);
		healthText.alignment = RIGHT;
		healthFill.alpha = reserveFill.alpha = healthText.alpha = ClientPrefs.data.healthBarAlpha;
		scrollFactor.set();
	}
	function bar(x:Float, y:Float, w:Float, h:Float, color:FlxColor):FlxSprite
	{
		var sprite = new FlxSprite(x, y).makeGraphic(1, 1, FlxColor.WHITE);
		sprite.color = color; sprite.scale.set(w, h); sprite.updateHitbox(); sprite.origin.set(); sprite.offset.set(); add(sprite); return sprite;
	}
	function label(x:Float, y:Float, width:Float, text:String, size:Int, color:FlxColor = FlxColor.WHITE):FlxText
	{
		var field = new FlxText(x, y, width, text, size);
		field.setFormat(Paths.font('hslice-vcr.ttf'), size, color);
		field.scrollFactor.set(); add(field); return field;
	}
	public function refresh(scoreValue:Int, comboValue:Int, missesValue:Int, rating:Float, health:Float, full:Float = 2):Void
	{
		function number(value:Int):String return NumberFormat.group(Std.string(value), ClientPrefs.data.threeDigitSeparator);
		score.text = number(scoreValue); combo.text = number(comboValue); misses.text = number(missesValue);
		accuracy.text = Math.isFinite(rating) && rating >= 0 ? FlxMath.roundDecimal(rating * 100, 2) + '%' : 'N/A';
		healthFill.scale.x = 784 * FlxMath.bound(health / full, 0, 1);
		reserveFill.scale.x = 520 * FlxMath.bound((health - full) / full, 0, 1);
		reserveFill.visible = health > full;
		healthText.text = (health > full ? 'OVERHEAL ' : 'HEALTH ') + FlxMath.roundDecimal(health * 100 / full, 1) + '%';
	}
}
