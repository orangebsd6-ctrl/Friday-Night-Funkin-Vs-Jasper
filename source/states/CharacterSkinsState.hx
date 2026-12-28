package states;

import backend.CharacterSkins;
import backend.CharacterSkins.CharacterSkin;
import backend.ui.FunkinMenuBackdrop;
import objects.Character;

class CharacterSkinsState extends MusicBeatState
{
	var ids:Array<String>=[];
	var selected=0;
	var choice=0;
	var choices:Array<CharacterSkin>=[];
	var rows:Array<Alphabet>=[];
	var preview:Character;
	var detail:FlxText;
	var footer:FlxText;
	override function create():Void
	{
		add(new FunkinMenuBackdrop('Character Skins',0xFFFDE871));
		add(new FlxSprite(650,100).makeGraphic(580,510,0x99000000));
		ids=CharacterSkins.refresh();
		for(i in 0...5){var row=new Alphabet(60,156+i*88,'',true);add(row);rows.push(row);}
		detail=FunkinMenuBackdrop.label(680,110,520,'',22);add(detail);
		footer=FunkinMenuBackdrop.label(25,FlxG.height-49,FlxG.width-50,'',16);add(footer);
		refresh(true);super.create();
	}
	function refresh(reload:Bool):Void
	{
		if(ids.length==0){detail.text='No compatible mod skins installed.\nA skin needs a matching base-character JSON\nand its PNG/XML sprite sheet.';footer.text='ESC: main menu';return;}
		var id=ids[selected];choices=CharacterSkins.catalog.get(id);
		if(reload)
		{
			choice=0;var saved=ClientPrefs.data.characterSkins.get(id);
			for(i=>skin in choices)if(skin.mod==saved)choice=i+1;
		}
		var first=Std.int(selected/5)*5;
		for(i=>row in rows)
		{
			var n=first+i;row.visible=n<ids.length;if(!row.visible)continue;
			row.text=(n==selected?'> ':'')+ids[n];row.setScale(.6);row.alpha=n==selected?1:.55;
			if(row.width>540)row.setScale(.6*540/row.width);
		}
		var entry=choice==0?null:choices[choice-1];
		var active=entry==null?!ClientPrefs.data.characterSkins.exists(id):ClientPrefs.data.characterSkins.get(id)==entry.mod;
		detail.text='< '+(entry==null?'Original':entry.name)+' >\n'+(active?'Applied':'ENTER to apply')+'  ['+(choice+1)+' / '+(choices.length+1)+']';
		if(preview!=null){remove(preview);preview.destroy();preview=null;}
		var old=CharacterSkins.disabled;CharacterSkins.disabled=true;
		try
		{
			preview=backend.PlayerRoster.inMod('',()->new Character(0,0,id,id.startsWith('bf'),true));
			if(entry!=null)preview.loadCharacterFile(CharacterSkins.document(entry));
		}
		catch(e:Dynamic){detail.text+='\nCould not load preview: '+e;}
		CharacterSkins.disabled=old;
		if(preview!=null)
		{
			var factor=Math.min(470/Math.max(1,preview.width),365/Math.max(1,preview.height));
			preview.scale.scale(factor);preview.updateHitbox();preview.setPosition(940-preview.width/2,580-preview.height);add(preview);
		}
		footer.text='UP/DOWN: character | LEFT/RIGHT: skin | ENTER: apply | R: original | ESC: back\nCompatible character art only; the mod stays disabled.';
	}
	override function update(elapsed:Float):Void
	{
		if(controls.BACK){MusicBeatState.switchState(new MainMenuState());return;}
		if(ids.length>0)
		{
			var move=controls.UI_UP_P?-1:controls.UI_DOWN_P?1:0;
			if(move!=0){selected=FlxMath.wrap(selected+move,0,ids.length-1);FunkinMenuBackdrop.scroll();refresh(true);}
			var swap=controls.UI_LEFT_P?-1:controls.UI_RIGHT_P?1:0;
			if(swap!=0){choice=FlxMath.wrap(choice+swap,0,choices.length);FunkinMenuBackdrop.scroll();refresh(false);}
			if(controls.ACCEPT || FlxG.keys.justPressed.R)
			{
				if(FlxG.keys.justPressed.R)choice=0;
				if(choice==0)ClientPrefs.data.characterSkins.remove(ids[selected]);else ClientPrefs.data.characterSkins.set(ids[selected],choices[choice-1].mod);
				ClientPrefs.saveSettings();FlxG.sound.play(Paths.sound('confirmMenu'),.4);refresh(false);
			}
		}
		super.update(elapsed);
	}
}
