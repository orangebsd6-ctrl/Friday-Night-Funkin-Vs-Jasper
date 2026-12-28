package objects;

import backend.animation.PsychAnimationController;

import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;

class StrumNote extends FlxSprite
{
	public var rgbShader:RGBShaderReference;
	public var resetAnim:Float = 0;
	private var noteData:Int = 0;
	public var keyCount:Int;
	public var direction:Float = 90;
	public var downScroll:Bool = false;
	public var sustainReduce:Bool = true;
	private var player:Int;
	var jasperKick:Float = 1;

	public var texture(default, set):String = null;

	private function set_texture(value:String):String
	{
		if(texture != value)
		{
			texture = value;
			reloadNote();
		}
		return value;
	}

	public var useRGBShader:Bool = true;

	public function new(x:Float, y:Float, leData:Int, player:Int, laneCount:Int = 0)
	{
		keyCount = laneCount > 0 ? laneCount : backend.MultiKey.count(PlayState.SONG);
		animation = new PsychAnimationController(this);

		rgbShader = new RGBShaderReference(this, Note.initializeGlobalRGBShader(leData,keyCount));
		rgbShader.enabled = false;

		if(PlayState.SONG != null && PlayState.SONG.disableNoteRGB)
			useRGBShader = false;

		var arr = backend.MultiKey.colors(leData,keyCount,PlayState.isPixelStage);

		if(arr != null && arr.length >= 3)
		{
			@:bypassAccessor
			{
				rgbShader.r = arr[0];
				rgbShader.g = arr[1];
				rgbShader.b = arr[2];
			}
		}

		noteData = leData;
		this.player = player;
		this.noteData = leData;
		this.ID = noteData;

		super(x, y);

		var skin:String = null;

		if(PlayState.SONG != null &&
			PlayState.SONG.arrowSkin != null &&
			PlayState.SONG.arrowSkin.length > 1)
		{
			skin = PlayState.SONG.arrowSkin;
		}
		else
		{
			skin = backend.MultiKey.defaultSkin(Note.defaultNoteSkin);
		}

		var customSkin:String = skin + Note.getNoteSkinPostfix();

		if(Paths.fileExists('images/$customSkin.png', IMAGE))
			skin = customSkin;

		texture = skin;

		scrollFactor.set();

		playAnim('static');
	}

	public function reloadNote()
	{
		var lastAnim:String = null;

		if(animation.curAnim != null)
			lastAnim = animation.curAnim.name;

		var atlas = PlayState.isPixelStage ? null : Paths.getSparrowAtlas(texture);
		if(backend.MultiKey.shaggyAtlas(atlas))
		{
			frames=atlas;var glyph=backend.MultiKey.glyph(noteData,keyCount);
			animation.addByPrefix('static','arrow'+['LEFT','DOWN','UP','RIGHT','SPACE'][backend.MultiKey.direction(noteData,keyCount)]);
			animation.addByPrefix('pressed',glyph+' press',24,false);animation.addByPrefix('confirm',glyph+' confirm',24,false);
			useRGBShader=false;
			setGraphicSize(Std.int(width*backend.ArrowLayout.noteScale*backend.MultiKey.scale(keyCount)));
		}
		else if(backend.MultiKey.direction(noteData,keyCount)==4)
		{
			MultiKeyCenter.load(this);
			animation.add('static',[0]); animation.add('pressed',[2],12,false); animation.add('confirm',[3,1],24,false);
			setGraphicSize(Std.int(160*backend.ArrowLayout.noteScale*backend.MultiKey.scale(keyCount)));
		}
		else if(PlayState.isPixelStage)
		{
			loadGraphic(Paths.image('pixelUI/' + texture));

			width = width / 4;
			height = height / 5;

			loadGraphic(
				Paths.image('pixelUI/' + texture),
				true,
				Math.floor(width),
				Math.floor(height)
			);

			antialiasing = false;

			setGraphicSize(
				Std.int(width * PlayState.daPixelZoom * backend.MultiKey.scale(keyCount))
			);

			animation.add('green', [6]);
			animation.add('red', [7]);
			animation.add('blue', [5]);
			animation.add('purple', [4]);

			switch(backend.MultiKey.singDirection(noteData,keyCount))
			{
				case 0:
					animation.add('static', [0]);
					animation.add('pressed', [4, 8], 12, false);
					animation.add('confirm', [12, 16], 24, false);

				case 1:
					animation.add('static', [1]);
					animation.add('pressed', [5, 9], 12, false);
					animation.add('confirm', [13, 17], 24, false);

				case 2:
					animation.add('static', [2]);
					animation.add('pressed', [6, 10], 12, false);
					animation.add('confirm', [14, 18], 12, false);

				case 3:
					animation.add('static', [3]);
					animation.add('pressed', [7, 11], 12, false);
					animation.add('confirm', [15, 19], 24, false);
			}
		}
		else
		{
			frames = atlas;

			animation.addByPrefix('green', 'arrowUP');
			animation.addByPrefix('blue', 'arrowDOWN');
			animation.addByPrefix('purple', 'arrowLEFT');
			animation.addByPrefix('red', 'arrowRIGHT');

			antialiasing = ClientPrefs.data.antialiasing;

			setGraphicSize(Std.int(width * backend.ArrowLayout.noteScale * backend.MultiKey.scale(keyCount)));

			switch(backend.MultiKey.singDirection(noteData,keyCount))
			{
				case 0:
					animation.addByPrefix('static', 'arrowLEFT');
					animation.addByPrefix('pressed', 'left press', 24, false);
					animation.addByPrefix('confirm', 'left confirm', 24, false);

				case 1:
					animation.addByPrefix('static', 'arrowDOWN');
					animation.addByPrefix('pressed', 'down press', 24, false);
					animation.addByPrefix('confirm', 'down confirm', 24, false);

				case 2:
					animation.addByPrefix('static', 'arrowUP');
					animation.addByPrefix('pressed', 'up press', 24, false);
					animation.addByPrefix('confirm', 'up confirm', 24, false);

				case 3:
					animation.addByPrefix('static', 'arrowRIGHT');
					animation.addByPrefix('pressed', 'right press', 24, false);
					animation.addByPrefix('confirm', 'right confirm', 24, false);
			}
		}

		updateHitbox();

		if(lastAnim != null)
		{
			// If this is an opponent receptor, don't restore a
			// pressed/confirm animation after reloading.
			if(player == 0 && !ClientPrefs.data.animatedOpponentArrows &&
				(lastAnim == 'pressed' || lastAnim == 'confirm'))
			{
				lastAnim = 'static';
			}

			playAnim(lastAnim, true);
		}
	}

	public function playerPosition(?layoutWidth:Float)
	{
		if(layoutWidth == null) layoutWidth = FlxG.width;
		x += Note.swagWidth * noteData;
		x += 50;
		x += ((layoutWidth / 2) * player);
	}

	override function update(elapsed:Float)
	{
		jasperKick = Math.min(1, jasperKick + elapsed);
		if(player == 0 && !ClientPrefs.data.animatedOpponentArrows && animation.curAnim != null && animation.curAnim.name != 'static') playAnim('static', true);
		if(resetAnim > 0)
		{
			resetAnim -= elapsed;

			if(resetAnim <= 0)
			{
				playAnim('static');
				resetAnim = 0;
			}
		}

		super.update(elapsed);
	}

	override public function draw():Void
	{
		var sx = scale.x, sy = scale.y, oldAngle = angle, oldAlpha=alpha;
		if(backend.NoteHitStyle.resolve()=='Forever' && animation.curAnim!=null && animation.curAnim.name!='confirm')alpha*=.8;
		if(backend.NoteHitStyle.isJasper() && jasperKick < 0.4)
		{
			var kick = Math.exp(-jasperKick * 20);
			scale.set(sx * (1 + 0.16 * kick), sy * (1 - 0.10 * kick));
			angle += (noteData % 2 == 0 ? -1 : 1) * 4 * kick;
		}
		super.draw();
		scale.set(sx, sy); angle = oldAngle;alpha=oldAlpha;
	}

	public function playAnim(anim:String, ?force:Bool = false)
	{
		if(player == 0 && !ClientPrefs.data.animatedOpponentArrows && (anim == 'pressed' || anim == 'confirm'))
		{anim = 'static'; force = true;}
		if(anim == 'confirm' && backend.NoteHitStyle.isJasper()) jasperKick = 0;
		if(anim == 'static') jasperKick = 1;

		animation.play(anim, force);

		if(animation.curAnim != null)
		{
			centerOffsets();
			centerOrigin();
		}

		/*
		 * Keep the original RGB shader behavior.
		 * This does NOT create a new sprite or alter the
		 * receptor's size, position, direction, or texture.
		 */
		if(useRGBShader)
		{
			rgbShader.enabled =
				(animation.curAnim != null &&
				animation.curAnim.name != 'static');
		}
	}
}
