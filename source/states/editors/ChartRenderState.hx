package states.editors;

import backend.Highscore;
import backend.Song;
import backend.WeekData;
import states.LoadingState;
import states.PlayState;

/** Song and difficulty picker shared by chart showcases and video rendering. */
class ChartRenderState extends MusicBeatState
{
	static var lastTestSelection:Int = 0;
	static var lastTestDifficulty:String = 'Normal';
	var testMode:Bool;
	var difficultyIndex:Int = 0;
	var availableDifficulties:Array<Int> = [];

	public function new(testMode:Bool = false)
	{
		super();
		this.testMode = testMode;
		if(testMode) selected = lastTestSelection;
	}
	var songs:Array<RenderSong> = [];
	var labels:FlxTypedGroup<Alphabet>;
	var selected:Int = 0;
	var title:FlxText;
	var help:FlxText;
	var dependency:FlxText;
	var ffmpegReady:Bool = false;

	override function create()
	{
		WeekData.reloadWeekFiles(false);
		for (weekIndex in 0...WeekData.weeksList.length)
		{
			var week = WeekData.weeksLoaded.get(WeekData.weeksList[weekIndex]);
			if (week == null) continue;
			for (song in week.songs)
				songs.push(new RenderSong(song[0], weekIndex, week.folder));
		}

		add(new backend.ui.FunkinMenuBackdrop('', 0xFF9271FD));
		title = new FlxText(0, 22, FlxG.width, testMode ? 'CHART TEST' : 'CHART RENDERER', 40);
		title.setFormat(Paths.font('vcr.ttf'), 40, FlxColor.WHITE, CENTER);
		add(title);
		help = new FlxText(20, FlxG.height - 54, FlxG.width - 40,
			'ENTER: render  •  LEFT/RIGHT: FPS  •  BACK: editor menu', 16);
		help.setFormat(Paths.font('vcr.ttf'), 16, 0xFFDCCBFF, CENTER);
		add(help);
		dependency = new FlxText(30, 78, FlxG.width - 60, '', 17);
		dependency.setFormat(Paths.font('vcr.ttf'), 17, 0xFFFFCC88, CENTER);
		add(dependency);
		if(testMode) dependency.text = 'Autoplay showcase with stages, characters and scripts.\nScores and achievements are not saved. No video is recorded.';
		else checkFFmpeg();

		labels = new FlxTypedGroup<Alphabet>();
		add(labels);
		for (i in 0...7)
		{
			var item=new Alphabet(80,FlxG.height*.48,'',true);item.isMenuItem=true;labels.add(item);
		}
		selected = Std.int(FlxMath.bound(selected, 0, Math.max(0, songs.length - 1)));
		prepareSelection();
		refresh();
		super.create();
	}

	override function update(elapsed:Float)
	{
		if (controls.UI_UP_P) change(-1);
		if (controls.UI_DOWN_P) change(1);
		if(subState != null) {super.update(elapsed);return;}
		if(controls.UI_LEFT_P) changeDifficulty(-1);
		if(controls.UI_RIGHT_P) changeDifficulty(1);
		if(!testMode && FlxG.keys.justPressed.TAB) {persistentUpdate=false;openSubState(new options.ChartRendererSettingsSubState());return;}
		if(!testMode && FlxG.keys.justPressed.T) {checkFFmpeg();if(ffmpegReady){var error=backend.ChartRenderConfig.test(ChartRenderSession.ffmpeg);dependency.text=error==''?'Encoder test passed.':error;}return;}
		if (controls.BACK) MusicBeatState.switchState(new MasterEditorMenu());
		if (!testMode && FlxG.keys.justPressed.R) checkFFmpeg();
		if (!testMode && FlxG.keys.justPressed.W) { ClientPrefs.data.renderWatermark = !ClientPrefs.data.renderWatermark; ClientPrefs.saveSettings();refresh(); }
		if (controls.ACCEPT && songs.length > 0) beginRender();
		super.update(elapsed);
	}

	override function closeSubState():Void {super.closeSubState();persistentUpdate=true;ClientPrefs.saveSettings();checkFFmpeg();refresh();}

	function change(amount:Int):Void
	{
		if (songs.length == 0) return;
		selected = FlxMath.wrap(selected + amount, 0, songs.length - 1);
		if(testMode) lastTestSelection = selected;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		prepareSelection();
		refresh();
	}

	function prepareSelection():Void
	{
		availableDifficulties = [];
		if(songs.length == 0) return;
		var choice = songs[selected];
		Mods.currentModDirectory = choice.folder;
		PlayState.storyWeek = choice.week;
		Difficulty.loadFromWeek();
		var songPath = Paths.formatToSongPath(choice.name);
		var vslice = backend.VSliceMods.getEntry(songPath);
		for(i in 0...Difficulty.list.length)
			if((vslice != null && backend.vslice.Format.list(vslice.metadata.playData.difficulties).contains(Difficulty.getString(i,false).toLowerCase())) || Paths.fileExists('data/$songPath/${Highscore.formatSong(songPath, i)}.json', TEXT))
				availableDifficulties.push(i);
		
		var preferred = Difficulty.list.indexOf(testMode ? lastTestDifficulty : Difficulty.getDefault());
		difficultyIndex = availableDifficulties.indexOf(preferred);
		if(difficultyIndex < 0) difficultyIndex = 0;
	}

	function changeDifficulty(amount:Int):Void
	{
		if(availableDifficulties.length == 0) return;
		difficultyIndex = FlxMath.wrap(difficultyIndex + amount, 0, availableDifficulties.length - 1);
		lastTestDifficulty = Difficulty.getString(availableDifficulties[difficultyIndex], false);
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		refresh();
	}

	function refresh():Void
	{
		if(testMode)
			help.text = songs.length == 0 ? 'No songs found.  •  BACK: debug menu' :
				'ENTER: test  •  LEFT/RIGHT: ' + (availableDifficulties.length>0?Difficulty.getString(availableDifficulties[difficultyIndex]):'No chart') + '  •  BACK: debug menu';
		else help.text = 'ENTER: '+(ClientPrefs.data.renderPreview?'preview':'render')+' | LEFT/RIGHT: '+(availableDifficulties.length>0?Difficulty.getString(availableDifficulties[difficultyIndex]):'No chart')+' | TAB: settings | T: test encoder\n'+backend.ChartRenderConfig.fps()+' FPS | '+ClientPrefs.data.renderCodec+' | '+ClientPrefs.data.renderEncodeMode+' | W: watermark '+(ClientPrefs.data.renderWatermark?'ON':'OFF')+' | ESC: back';
		for (i => item in labels.members)
		{
			var index=selected+i-3;item.visible=item.active=index>=0 && index<songs.length;
			if(!item.visible)continue;
			item.text=songs[index].name;item.setScale(.7);
			if(item.width>FlxG.width-180)item.setScale(.7*(FlxG.width-180)/item.width);
			item.targetY=i-3;item.alpha=index==selected?1:.5;
		}

	}

	function beginRender():Void
	{
		if(availableDifficulties.length==0){dependency.text='No available chart for this song.';return;}
		if(!testMode && !ClientPrefs.data.renderPreview) {
			checkFFmpeg();
			if(!ffmpegReady) return;
			var error=backend.ChartRenderConfig.test(ChartRenderSession.ffmpeg);if(error!=''){dependency.text='Encoder unavailable. Choose another codec in TAB settings.\n'+error;return;}
		}
		var choice = songs[selected];
		Mods.currentModDirectory = choice.folder;
		PlayState.isStoryMode = false;
		PlayState.storyWeek = choice.week;
		PlayState.storyDifficulty = availableDifficulties[difficultyIndex];
		var songPath = Paths.formatToSongPath(choice.name);
		try {
			Song.loadFromJson(Highscore.formatSong(songPath, PlayState.storyDifficulty), songPath);
		}
		catch(e:Dynamic) {
			dependency.text = 'Could not load this chart:\n' + Std.string(e);
			FlxG.sound.play(Paths.sound('cancelMenu'));
			return;
		}
		PlayState.chartingMode = false;
		PlayState.startOnTime = 0;
		PlayState.deathCounter = 0;
		if(testMode) lastTestDifficulty = Difficulty.getString(null, false);
		ChartRenderSession.songName = choice.name;
		ChartRenderSession.outputLabel = songPath;
		LoadingState.prepareToSong();
		LoadingState.loadAndSwitchState(new ChartRenderPlayState(testMode), false);
	}

	function checkFFmpeg():Void
	{
		if(ClientPrefs.data.renderPreview){dependency.text=ChartRenderSession.error!=''?ChartRenderSession.error:'Preview mode: fixed recording clock, botplay, no video file. TAB opens settings.';ChartRenderSession.error='';return;}
		ffmpegReady = ChartRenderSession.findFFmpeg();
		dependency.text = ffmpegReady ? ChartRenderSession.error :
			'FFmpeg is required to render videos.\nDownload a Windows build from ffmpeg.org/download.html, then place ffmpeg.exe\nbeside JasperEngine.exe or add its bin folder to PATH. Restart the game after changing PATH.\nPress R to check again. See docs/CHART-RENDERER.md for details.';
		ChartRenderSession.error = '';
	}
}

class RenderSong
{
	public var name:String;
	public var week:Int;
	public var folder:String;
	public function new(name:String, week:Int, folder:String) { this.name = name; this.week = week; this.folder = folder; }
}

class ChartRenderSession
{
	public static var fps:Int = 60;
	public static var watermark:Bool = true;
	public static var songName:String = '';
	public static var outputLabel:String = 'render';
	public static var ffmpeg:String = 'ffmpeg';
	public static var error:String = '';
	public static function findFFmpeg():Bool
	{
		#if sys
		var local = haxe.io.Path.directory(Sys.programPath()) + '/ffmpeg' + #if windows '.exe' #else '' #end;
		var candidates = sys.FileSystem.exists(local) ? [local, 'ffmpeg'] : ['ffmpeg'];
		for(candidate in candidates)
		{
			try
			{
				var process = new sys.io.Process(candidate, ['-version']);
				process.stdout.readAll();
				var code = process.exitCode();
				process.close();
				if(code == 0) {ffmpeg = candidate; return true;}
			}
			catch(e:Dynamic) {}
		}
		#end
		return false;
	}
}
