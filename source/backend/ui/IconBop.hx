package backend.ui;

class IconBop
{
	public static final styles:Array<String> = ['Jasper', 'Psych', 'Match HUD', 'V-Slice', 'Kade', 'Codename', 'H-Slice+JS', 'JS Engine', 'Forever', 'FPS Plus', 'Swing', 'Squash', 'Bounce', 'Heartbeat', 'Off'];

	public var style(default, null):String = 'Psych';
	public var strength(default, null):Float = 1;
	public var scaleX(default, null):Float = 1;
	public var scaleY(default, null):Float = 1;
	public var angle(default, null):Float = 0;
	public var offsetY(default, null):Float = 0;
	var time:Float = 0;
	var beatSeconds:Float = 0.5;
	var peak:Float = 0;
	var direction:Float = 1;
	var active:Bool = false;
	var player:Bool;

	public function new(player:Bool = false)
		this.player = player;

	public static function normalize(style:String):String
		return styles.contains(style) ? style : 'Psych';

	public static function resolve(style:String, hudStyle:String):String
	{
		style = normalize(style);
		if(style != 'Match HUD') return style;
		return ['Jasper', 'V-Slice', 'Psych', 'Kade', 'Codename', 'H-Slice+JS', 'JS Engine', 'Forever', 'FPS Plus'].contains(hudStyle) ? hudStyle : 'Psych';
	}

	public static function clampStrength(value:Float):Float
		return Math.isFinite(value) ? Math.max(0, Math.min(2, value)) : 1;

	public function configure(style:String, strength:Float):Bool
	{
		style = resolve(style, 'Psych');
		strength = clampStrength(strength);
		if(this.style == style && this.strength == strength) return false;
		this.style = style;
		this.strength = strength;
		reset();
		return true;
	}

	public function reset():Void
	{
		scaleX = scaleY = 1;
		angle = offsetY = peak = time = 0;
		active = false;
	}

	public function beat(beat:Int, seconds:Float, playbackRate:Float = 1):Void
	{
		if(style == 'Off' || strength == 0) {reset(); return;}
		beatSeconds = Math.isFinite(seconds) && seconds > 0 ? seconds : 0.5;
		direction = (beat % 2 == 0 ? 1 : -1) * (player ? 1 : -1);
		var kick = style == 'Kade' && Math.abs(playbackRate - 1) > 0.0001 ? 4 / 150 : 0.2;
		peak = strength * kick;
		if(style == 'Kade' || style == 'V-Slice' || style == 'Forever') peak += Math.max(0, scaleX - 1);
		peak = Math.min(peak, 0.8);
		time = 0;
		active = true;
		sample();
	}

	public function update(elapsed:Float, ?currentScaleX:Float, ?currentScaleY:Float):Void
	{
		if(!Math.isFinite(elapsed) || elapsed <= 0) return;
		if(style == 'Psych' || style == 'Kade' || style == 'Codename' || style == 'JS Engine' || style == 'H-Slice+JS' || style == 'Forever')
		{
			var decay = style == 'Forever' ? Math.pow(0.85,elapsed*60) : style == 'H-Slice+JS' ? Math.exp(-(60 / beatSeconds) / 24 * elapsed) : style == 'JS Engine' ? Math.max(0, 1 - elapsed * 9) : style == 'Kade' ? Math.pow(0.5, elapsed * 60) : style == 'Codename' ? Math.pow(0.67, elapsed * 60) : Math.exp(-elapsed * 9);
			var x = currentScaleX != null && Math.isFinite(currentScaleX) ? currentScaleX : scaleX;
			var y = currentScaleY != null && Math.isFinite(currentScaleY) ? currentScaleY : scaleY;
			scaleX = 1 + (x - 1) * decay;
			scaleY = style == 'Codename' ? 1 + (y - 1) * decay : scaleX;
			return;
		}
		if(!active) return;
		time += elapsed;
		sample();
	}

	function sample():Void
	{
		angle = offsetY = 0;
		switch(style)
		{
			case 'FPS Plus':
				var remaining=Math.max(0,1-time/.33);scaleX=scaleY=1+peak*Math.pow(remaining,5);
			case 'V-Slice':
				// Upstream uses a linear return lasting two steps, capped at 175 ms.
				var remaining = Math.max(0, 1 - time / Math.min(beatSeconds * 0.5, 0.175));
				scaleX = scaleY = 1 + peak * remaining;
			case 'Forever':
				scaleX=scaleY=1+peak*Math.pow(.85,time*60);
			case 'Kade':
				// Preserve the 60 Hz snapback without changing its speed with frame rate.
				scaleX = scaleY = 1 + peak * Math.pow(0.5, time * 60);
			case 'Codename':
				scaleX = scaleY = 1 + peak * Math.pow(0.67, time * 60);
			case 'Jasper':
				var spring = Math.exp(-time * 12) * strength;
				scaleX = 1 + 0.16 * Math.cos(time * 22) * spring;
				scaleY = 1 + 0.24 * Math.cos(time * 22) * spring;
				angle = direction * 8 * Math.sin(time * 18) * spring;
				offsetY = -12 * Math.sin(Math.min(1, time / 0.35) * Math.PI) * spring;
			case 'Swing':
				var decay = Math.exp(-time * 10);
				scaleX = scaleY = 1 + 0.12 * strength * decay;
				angle = direction * 14 * strength * decay;
			case 'Squash':
				var wave = Math.cos(time * 24) * Math.exp(-time * 12) * strength;
				scaleX = 1 + 0.24 * wave;
				scaleY = 1 - 0.18 * wave;
			case 'Bounce':
				var progress = Math.min(1, time / Math.min(beatSeconds * 0.8, 0.4));
				offsetY = -24 * strength * 4 * progress * (1 - progress);
				scaleX = scaleY = 1 + 0.12 * strength * (1 - progress);
			case 'Heartbeat':
				var progress = time / beatSeconds;
				var first = Math.max(0, 1 - progress / 0.18);
				var second = progress < 0.28 ? 0 : Math.max(0, 1 - (progress - 0.28) / 0.22);
				scaleX = scaleY = 1 + strength * (0.2 * first + 0.12 * second);
			default:
				scaleX = scaleY = 1 + peak * Math.exp(-time * 9);
		}
	}
}
