package objects;

class HealthIcon extends FlxSprite
{
	public var sprTracker:FlxSprite;
	private var isPlayer:Bool = false;
	private var char:String = '';
	var bopMotion:IconBop;
	var appliedBopAngle:Float = 0;
	var nativeIconScale:Float = 1;

	public function new(char:String = 'face', isPlayer:Bool = false, ?allowGPU:Bool = true)
	{
		super();
		this.isPlayer = isPlayer;
		bopMotion = new IconBop(isPlayer);
		changeIcon(char, allowGPU);
		scrollFactor.set();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (sprTracker != null)
			setPosition(sprTracker.x + sprTracker.width + 12, sprTracker.y - 30);
	}

	private var iconOffsets:Array<Float> = [0, 0];

	public function bop(beat:Int, beatSeconds:Float, style:String, strength:Float = 1, playbackRate:Float = 1, baseScale:Float = 1):Void
	{
		bopMotion.configure(style, strength);
		bopMotion.beat(beat, beatSeconds, playbackRate);
		applyBop(baseScale);
	}

	public function updateBop(elapsed:Float, style:String, strength:Float = 1, baseScale:Float = 1):Void
	{
		var changed = bopMotion.configure(style, strength);
		bopMotion.update(elapsed, changed ? null : scale.x / (baseScale*nativeIconScale), changed ? null : scale.y / (baseScale*nativeIconScale));
		applyBop(baseScale);
	}

	function applyBop(baseScale:Float):Void
	{
		scale.set(bopMotion.scaleX * baseScale * nativeIconScale, bopMotion.scaleY * baseScale * nativeIconScale);
		angle += bopMotion.angle - appliedBopAngle;
		appliedBopAngle = bopMotion.angle;
		updateHitbox();
		offset.y -= bopMotion.offsetY * baseScale;
	}

	public function changeIcon(char:String, ?allowGPU:Bool = true) {
		char = backend.VSliceMods.icon(char);
		if(this.char != char) {
			var name:String = 'icons/' + char;
			if(!Paths.fileExists('images/' + name + '.png', IMAGE)) name = 'icons/icon-' + char; //Older versions of psych engine's support
			if(!Paths.fileExists('images/' + name + '.png', IMAGE)) name = 'icons/icon-face'; //Prevents crash from missing icon
			
			var graphic = Paths.image(name, allowGPU);
			var iSize:Float = Math.round(graphic.width / graphic.height);
			loadGraphic(graphic, true, Math.floor(graphic.width / iSize), Math.floor(graphic.height));
			nativeIconScale = 150 / frameHeight;
			scale.set(nativeIconScale,nativeIconScale);
			updateHitbox();
			iconOffsets[0] = (frameWidth-width)*.5;
			iconOffsets[1] = (frameHeight-height)*.5;
			updateHitbox();

			animation.add(char, [for(i in 0...frames.frames.length) i], 0, false, isPlayer);
			animation.play(char);
			this.char = char;

			if(char.endsWith('-pixel'))
				antialiasing = false;
			else
				antialiasing = ClientPrefs.data.antialiasing;
		}
	}

	public var autoAdjustOffset:Bool = true;
	override function updateHitbox()
	{
		super.updateHitbox();
		if(autoAdjustOffset)
		{
			offset.x = iconOffsets[0];
			offset.y = iconOffsets[1];
		}
	}

	public function getCharacter():String {
		return char;
	}
}
