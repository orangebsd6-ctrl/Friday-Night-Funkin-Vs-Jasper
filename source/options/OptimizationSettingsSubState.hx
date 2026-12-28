package options;

@:access(options.BaseOptionsMenu)
class OptimizationSettingsSubState extends BaseOptionsMenu
{
	var gcFeedback:FlxText;
	public function new()
	{
		title = Language.getPhrase('optimization_menu', 'Optimization');
		rpcTitle = 'Optimization Settings Menu';
		var option = new Option('Low Quality',
			'Disable extra background details to reduce loading time and improve performance.', 'lowQuality', BOOL);
		addOption(option);
		option = new Option('Unrender Hidden Arrows',
			'Skip drawing arrows fully covered by matching arrows.\nAll notes keep their timing and hit detection.', 'cullCoveredNotes', BOOL);
		addOption(option);
		option = new Option('Max Note Splashes',
			'Limit simultaneous note splash effects, or switch them off.\nLower limits reduce effect sprites and shader work.\nJudgements and hits still count normally.', 'noteSplashLimit', STRING, backend.PerformanceSettings.splashLimits);
		option.defaultValue = 'Unlimited';
		addOption(option);
		option = new Option('Splash Rate',
			'Maximum splash spawns per second across the strumline.\nLower rates reduce effect updates and drawing; all hits still count.', 'splashRate', STRING, backend.PerformanceSettings.splashRates);
		addOption(option);
		option = new Option('Automatic Song Previews',
			'Play instrumentals automatically when browsing New Freeplay.\nTurn off to skip loading audio on each selection.\nSPACE still starts a manual preview.', 'autoSongPreviews', BOOL);
		addOption(option);
		option = new Option('Freeplay Character Art',
			'Load the animated DJ in New Freeplay and opponent art in Classic Freeplay.\nTurn off to reduce menu loading time and memory usage.', 'freeplayCharacterArt', BOOL);
		addOption(option);
		option = new Option('Batch Dense Botplay',
			'On large charts, combine ordinary botplay arrows within one rendered frame.\nEvery note still counts toward combo, health and ratings.\nCustom note types and note callbacks are processed individually.', 'batchDenseBotplay', BOOL);
		addOption(option);
		option = new Option('Note Spawn Lead',
			'How early notes enter the active update group, before speed adjustments.\nShorter windows reduce active note updates, but notes may appear closer.\nHit timing stays the same; chart data remains loaded.', 'noteSpawnLead', INT);
		option.minValue = 1000; option.maxValue = 5000; option.changeValue = 250; option.scrollSpeed = 1000;
		option.displayFormat = '%v ms';
		addOption(option);
		option = new Option('Score Popups',
			'Show floating ratings and combo digits on note hits.\nTurn off to avoid creating these sprites and their fade tweens.\nThe HUD score, combo and accuracy still update.', 'scorePopups', BOOL);
		addOption(option);
		option = new Option('Popup Rate',
			'Maximum sets of rating/combo popups shown each second.\nUseful on dense charts; every note still scores normally.\nUnlimited keeps one set per hit.', 'popupRate', STRING, backend.PerformanceSettings.popupRates);
		option.defaultValue = 'Unlimited';
		addOption(option);
		option = new Option('3D Terrain Quality',
			'Resolution of the Bob-omb Battlefield terrain renderer.\nLow renders fewer pixels; characters and HUD stay sharp.\nAuto balances terrain detail against the requested framerate.', 'terrainQuality', STRING, backend.PerformanceSettings.terrainQualities);
		addOption(option);
		option = new Option('FPS Counter Refresh',
			'Milliseconds between FPS counter text updates.\nHigher values reduce diagnostic text rendering work.\nThis changes the counter, not the gameplay framerate.', 'fpsCounterRefresh', INT);
		option.minValue = 50; option.maxValue = 1000; option.changeValue = 50; option.scrollSpeed = 200;
		option.displayFormat = '%v ms';
		addOption(option);
		option = new Option('GPU Caching',
			'Keep texture data on the GPU to reduce RAM usage.\nRequires enough graphics memory; applies to newly loaded images.', 'cacheOnGPU', BOOL);
		addOption(option);
		option = new Option('Asset Cap',
			'Maximum unused images and sounds kept in the cache.\nOldest unused assets are released first; 0 keeps none.\nActive assets and current stage preloads are always protected.', 'assetlimit', INT);
		option.minValue = 0;
		option.maxValue = 50;
		option.defaultValue = 10;
		option.displayFormat = '%v unused assets';
		option.onChange = function() Paths.trimAssetCache();
		addOption(option);
		option = new Option('Cache Cleanup Interval',
			'Seconds between background cache cleanup and memory checks.\nLonger intervals reduce scanning work but keep idle assets longer.\nManual GC and state-transition cleanup still work immediately.', 'cacheCleanupInterval', INT);
		option.minValue = 1; option.maxValue = 30; option.displayFormat = '%v seconds';
		addOption(option);
		option = new Option('GC',
			'Automatic adds cleanup above 2 GB; Manual runs on demand.\nPress ACCEPT to release unused cache and collect memory now.\nA full collection may briefly pause the game.', 'gcMode', STRING, ['Automatic', 'Manual']);
		addOption(option);
		super();
		gcFeedback = new FlxText(FlxG.width - 440, 130, 420, '', 20);
		gcFeedback.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		gcFeedback.visible = false;
		add(gcFeedback);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		gcFeedback.visible = curOption != null && curOption.variable == 'gcMode';
		gcFeedback.x = FlxG.width - 440;
		if(gcFeedback.visible && nextAccept <= 0 && !controls.BACK && controls.ACCEPT)
		{
			var result = debug.MemoryMonitor.collect();
			gcFeedback.text = 'GC complete\n' + result.releasedAssets + ' unused assets released\n'
				+ debug.MemoryMonitor.format(result.reclaimedBytes) + ' of unused heap memory reclaimed';
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.5);
			if(Main.fpsVar != null) Main.fpsVar.updateText();
		}
	}
}
