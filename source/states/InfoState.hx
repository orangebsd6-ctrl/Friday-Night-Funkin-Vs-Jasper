package states;

import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.group.FlxGroup;
import flixel.graphics.FlxGraphic;

import states.MainMenuState;

import states.TitleState;
import openfl.utils.Assets;

class InfoState extends MusicBeatState
{
	public static var updateVersion(get, never):String;
	static function get_updateVersion():String return backend.UpdateManager.latestVersion != null ? backend.UpdateManager.latestVersion : "Not checked";
	// var leftState:Bool = false;
	// var okText:Alphabet;
	// var bg:FlxSprite;
	// var warnText:FlxText;
	// var subversionpath:String = "assets/embed/EngineData/subversion.txt";
    // var bferpath:String = "embed/EngineData/bfer.txt";

	var leftState:Bool = false;
	
    var subversion:String;
    var bfer:String;
    var majorfeat:String;
	var selectedSomethin:Bool = false;
	


	override function create()
	{
		super.create();
		subversion = 'proto';
        bfer = 'JasperEngine demo';
        majorfeat = 'Nothing yet!';

			persistentUpdate = false;
			MusicBeatState.switchState(new states.ErrorInfoState('JasperEngine Info\n

			Engine Version: ${MainMenuState.psychEngineVersion}\n
			Latest Version Available: ${updateVersion}\n
			Subversion: ${subversion}.\n
			Built For: ${bfer}\n
			Has major features: ${majorfeat}\n',
				// function() CoolUtil.browserLoad("https://github.com/ZeferXp/FNF-AtfsEngine/"),
				));
			return;
	}
}