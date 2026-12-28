package backend.ui;

/** Shared menu artwork for Jasper's tools; the working canvas stays separate. */
class FunkinMenuBackdrop extends FlxSpriteGroup
{
	public function new(title:String, tint:FlxColor = 0xFF9271FD, w:Int = 0, h:Int = 0)
	{
		super();
		if(w <= 0) w = FlxG.width;
		if(h <= 0) h = FlxG.height;
		var art = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		art.setGraphicSize(Std.int(art.width * Math.max(w / art.width, h / art.height)));
		art.updateHitbox(); art.setPosition((w - art.width) / 2, (h - art.height) / 2);
		art.color = tint; art.antialiasing = ClientPrefs.data.antialiasing; add(art);
		var shade = new FlxSprite().makeGraphic(w, h, 0x45000000); add(shade);
		add(new FlxSprite(0, 0).makeGraphic(w, 76, 0xD9000000));
		add(new FlxSprite(0, h - 54).makeGraphic(w, 54, 0xD9000000));
		if(title != '')
		{
			var heading = new objects.Alphabet(38, 17, title, true);
			heading.setScale(Math.min(0.52, (w - 76) / Math.max(1, heading.width)));
			add(heading);
		}
		scrollFactor.set();
	}
	public static function label(x:Float, y:Float, width:Float, value:String, size:Int = 20):FlxText
	{
		var text = new FlxText(x, y, width, value, size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		text.borderSize = 2; text.scrollFactor.set(); return text;
	}
	public static function button(x:Float,y:Float,label:String,action:Void->Void,w:Int=190,h:Int=38):PsychUIButton
	{
		var button=new PsychUIButton(x,y,label,action,w,h);
		button.text.setFormat(Paths.font('vcr.ttf'),h<32?14:20,FlxColor.WHITE,CENTER);
		button.normalStyle={bgColor:FlxColor.BLACK,textColor:FlxColor.WHITE,bgAlpha:.8};
		button.hoverStyle={bgColor:0xFFFFDF70,textColor:FlxColor.BLACK,bgAlpha:1};
		button.clickStyle={bgColor:FlxColor.WHITE,textColor:FlxColor.BLACK,bgAlpha:1};
		button.resize(w,h);return button;
	}
	public static function scroll():Void {FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);}
}
