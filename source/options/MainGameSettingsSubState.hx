package options;

import backend.UpdateManager;

class MainGameSettingsSubState extends BaseOptionsMenu
{
	var updateStatus:FlxText;

	public function new()
	{
		title = 'Main Game';
		rpcTitle = 'Main Game Settings';
		var check = new Option('Check For Updates',
			'Check GitHub for a newer JASPER release when you enter the main menu.', 'checkForUpdates', BOOL);
		check.onChange = function() {
			if(!ClientPrefs.data.checkForUpdates) ClientPrefs.data.autoUpdate = false;
			UpdateManager.resetCheck();
		};
		addOption(check);
		var auto = new Option('Auto Update',
			'Download and install new Windows releases from the main menu, then restart. Your mods and saves are kept.', 'autoUpdate', BOOL);
		auto.onChange = function() {
			if(ClientPrefs.data.autoUpdate) ClientPrefs.data.checkForUpdates = true;
			UpdateManager.resetCheck();
		};
		addOption(auto);
		super();
		updateStatus = new FlxText(30, 140, FlxG.width - 60, '', 18);
		updateStatus.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(updateStatus);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		updateStatus.text = 'JASPER ' + UpdateManager.VERSION + '  |  ' + UpdateManager.status;
	}
}
