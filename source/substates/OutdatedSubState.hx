package substates;

import backend.UpdateManager;

class OutdatedSubState extends MusicBeatSubstate
{
	public static var updateVersion(get, never):String;
	static function get_updateVersion():String return UpdateManager.latestVersion != null ? UpdateManager.latestVersion : UpdateManager.VERSION;
	var text:FlxText;
	var countdown:Float = -1;
	var started:Bool = false;
	var inputDelay:Float = 0.25;

	override function create()
	{
		super.create();
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xEE101020));
		text = new FlxText(50, 0, FlxG.width - 100, '', 24);
		text.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(text);
		if(ClientPrefs.data.autoUpdate && UpdateManager.canInstall) countdown = 5;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		inputDelay -= elapsed;
		if(inputDelay > 0) return;
		if(controls.BACK)
		{
			UpdateManager.cancel();
			FlxG.state.persistentUpdate = true;
			close();
			return;
		}
		if(countdown >= 0)
		{
			countdown -= elapsed;
			if(countdown <= 0) { countdown = -1; started = true; UpdateManager.download(); }
		}
		if(controls.ACCEPT && !UpdateManager.busy)
		{
			if(!UpdateManager.canInstall) CoolUtil.browserLoad(UpdateManager.RELEASES);
			else if(UpdateManager.ready) UpdateManager.install();
			else { countdown = -1; started = true; UpdateManager.download(); }
		}
		if(started && UpdateManager.ready && UpdateManager.error == null) UpdateManager.install();
		var action = !UpdateManager.canInstall ? 'ENTER: Open release page' :
			UpdateManager.ready ? 'ENTER: Restart and install' : UpdateManager.busy ? 'The game will restart after the update is verified.' :
			countdown >= 0 ? 'Auto update starts in ' + Math.ceil(countdown) + ' seconds.' : 'ENTER: Download, install and restart';
		text.text = 'JASPER ' + updateVersion + ' is available\nCurrent version: ' + UpdateManager.VERSION + '\n\n'
			+ UpdateManager.status + '\n\n' + (UpdateManager.error != null ? UpdateManager.error + '\n\n' : '')
			+ action + '\nESC: Later\n\nYour mods, saves, ROMs and renders are kept.\nUpdate options: Settings > Main Game';
		text.screenCenter(Y);
	}
}
