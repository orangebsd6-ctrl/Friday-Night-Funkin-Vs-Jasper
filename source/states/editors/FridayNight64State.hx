package states.editors;

#if windows
import backend.FridayNight64Server;
import haxe.crypto.Md5;
import openfl.events.DataEvent;
import openfl.events.ErrorEvent;
import openfl.geom.Rectangle;
import openfl.media.StageWebView;
import sys.FileSystem;
import sys.io.File;

private typedef FridayNight64Entry = { var label:String; var path:String; }

class FridayNight64State extends MusicBeatState
{
	static inline final US_MD5 = '20b854b239203baf6c961b850a4a51a2';
	var entries:Array<FridayNight64Entry> = [];
	var selected:Int = 0;
	var list:FlxText;
	var status:FlxText;
	var baseRom:String;
	var server:FridayNight64Server;
	var webView:StageWebView;
	var previousVolume:Float = 1;
	var playerStarted:Bool = false;
	var playerError:String;

	override function create():Void
	{
		super.create();
		add(new backend.ui.FunkinMenuBackdrop('',0xFF9271FD));
		add(new FlxSprite(40,190).makeGraphic(FlxG.width-80,FlxG.height-270,0xAA000000));
		var title = new FlxText(0, 25, FlxG.width, 'FRIDAYNIGHT64', 38);
		title.setFormat(Paths.font('vcr.ttf'), 38, FlxColor.WHITE, CENTER); add(title);
		status = new FlxText(40, 90, FlxG.width - 80, '', 18);
		status.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, CENTER); add(status);
		list = new FlxText(70, 210, FlxG.width - 140, '', 22);
		list.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE, LEFT); add(list);
		var help = new FlxText(25, FlxG.height - 65, FlxG.width - 50, 'UP/DOWN: choose   ENTER: play   ESC: back\nEmulatorJS downloads its runtime online. F10 returns to Jasper.', 16);
		help.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER); add(help);
		refreshEntries();
	}

	function refreshEntries():Void
	{
		entries = [];
		baseRom = findBaseRom();
		if(baseRom == null)
		{
			status.text = 'Super Mario 64 (USA) ROM not found or checksum does not match.\nPlace the unmodified NTSC-U .z64 in assets/64funkin/baserom.us.z64.';
			list.text = '';
			return;
		}
		entries.push({label:'Super Mario 64 (USA)', path:baseRom});
		var modNames = Mods.getModDirectories();
		for(mod in modNames)
		{
			var directory = Paths.mods(mod + '/64funkin');
			if(!FileSystem.exists(directory) || !FileSystem.isDirectory(directory)) continue;
			var files = FileSystem.readDirectory(directory);
			files.sort(Reflect.compare);
			for(file in files)
			{
				var ext = haxe.io.Path.extension(file).toLowerCase();
				var path = haxe.io.Path.join([directory, file]);
				if((ext == 'z64' || ext == 'n64' || ext == 'v64') && !FileSystem.isDirectory(path))
					entries.push({label:mod + ': ' + file, path:path});
			}
		}
		status.text = 'NTSC-U base ROM verified. Place patched ROM hacks in mods/<mod>/64funkin/.\nThe selected ROM is served locally; the emulator runtime is downloaded online.';
		selected = 0; updateList();
	}

	public static function findBaseRom():String
	{
		var choices:Array<String> = ['assets/64funkin/baserom.us.z64'];
		var appData = Sys.getEnv('APPDATA');
		if(appData != null) choices.push(haxe.io.Path.join([appData, 'sm64coopdx', 'Super Mario 64 (USA).z64']));
		if(appData != null) choices.push(haxe.io.Path.join([appData, 'sm64coopdx', 'baserom.us.z64']));
		for(path in choices)
		{
			try if(FileSystem.exists(path) && !FileSystem.isDirectory(path) && FileSystem.stat(path).size == 8388608 && Md5.make(File.getBytes(path)).toHex().toLowerCase() == US_MD5) return path catch(_:Dynamic) {}
		}
		return null;
	}

	function updateList():Void
	{
		var lines:Array<String> = [];
		var first = Std.int(Math.max(0, selected - 5));
		var last = Std.int(Math.min(entries.length, first + 10));
		for(i in first...last) lines.push((i == selected ? '> ' : '  ') + entries[i].label);
		list.text = lines.join('\n');
	}

	function launch():Void
	{
		if(!StageWebView.isSupported) {status.text = 'FridayNight64 needs the Microsoft WebView2 Runtime.'; return;}
		try
		{
			server = new FridayNight64Server(entries[selected].path);
			webView = new StageWebView({mediaPlaybackRequiresUserAction:false});
			webView.addEventListener('webViewMessage', onMessage);
			webView.addEventListener(ErrorEvent.ERROR, onError);
			webView.stage = FlxG.stage;
			resizeView();
			webView.loadURL(server.url);
			if(FlxG.sound.music != null) { previousVolume = FlxG.sound.music.volume; FlxG.sound.music.volume = 0; }
		}
		catch(e:Dynamic) { closePlayer(); status.text = 'Could not start FridayNight64: ' + Std.string(e); }
	}

	function resizeView():Void
	{
		if(webView != null) webView.viewPort = new Rectangle(0, 0, FlxG.stage.stageWidth, FlxG.stage.stageHeight);
	}
	function onMessage(event:DataEvent):Void
	{
		if(event.data == 'exit') closePlayer();
		else if(event.data == 'started') { playerStarted = true; trace('FridayNight64 game started'); }
		else if(event.data.startsWith('error:')) { playerError = event.data; trace('FridayNight64 ' + event.data); }
	}
	function onError(event:ErrorEvent):Void { playerError = event.text; closePlayer(); status.text = 'FridayNight64 could not load: ' + event.text; }
	function closePlayer():Void
	{
		if(webView != null) { webView.removeEventListener('webViewMessage', onMessage); webView.removeEventListener(ErrorEvent.ERROR, onError); webView.dispose(); webView = null; }
		if(server != null) {server.close(); server = null;}
		if(FlxG.sound.music != null) FlxG.sound.music.volume = previousVolume;
	}
	override function onResize(width:Int, height:Int):Void { super.onResize(width, height); resizeView(); }
	override function update(elapsed:Float):Void
	{
		if(webView == null)
		{
			if(entries.length > 0 && controls.UI_UP_P) {selected = FlxMath.wrap(selected - 1, 0, entries.length - 1); updateList();}
			if(entries.length > 0 && controls.UI_DOWN_P) {selected = FlxMath.wrap(selected + 1, 0, entries.length - 1); updateList();}
			if(entries.length > 0 && controls.ACCEPT) launch();
			if(controls.BACK) MusicBeatState.switchState(new MasterEditorMenu());
		}
		super.update(elapsed);
	}
	override function destroy():Void { closePlayer(); super.destroy(); }
}
#end
