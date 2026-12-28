package backend;

import haxe.Json;
import haxe.crypto.Base64;
import haxe.io.Path;

#if (windows && cpp)
import sys.thread.Thread;
import sys.thread.Deque;
@:cppFileCode('#include <windows.h>')
#end
class UpdateManager
{
	public static inline var VERSION = '0.1.1';
	public static inline var RELEASES = 'https://github.com/Vs-Jasper/fnf-jasperengine/releases';
	public static var latestVersion(default, null):String;
	public static var available(default, null):Bool = false;
	public static var prompted:Bool = false;
	public static var busy(default, null):Bool = false;
	public static var ready(default, null):Bool = false;
	public static var status(default, null):String = 'Updates are checked from the main menu.';
	public static var error(default, null):String;
	public static var canInstall(get, never):Bool;
	static var checked:Bool = false;
	static var release:Dynamic;
	static var work:String;
	static var progressClock:Float = 0;
	#if (windows && cpp)
	static var messages:Deque<Void->Void> = new Deque();
	static var listening:Bool = false;
	#end

	/** Also accepts the engine's older z.0.1.0 display prefix. */
	public static function versionParts(value:String):Array<Int>
	{
		if(value == null) return null;
		var pattern = ~/^(?:v|z\.)?(\d+)\.(\d+)\.(\d+)$/i;
		if(!pattern.match(value.trim())) return null;
		var result = [];
		for(i in 1...4) {
			var n = Std.parseInt(pattern.matched(i));
			if(n == null || n < 0 || pattern.matched(i).length > 8) return null;
			result.push(n);
		}
		return result;
	}

	public static function isNewer(remote:String, current:String):Bool
	{
		var a = versionParts(remote), b = versionParts(current);
		if(a == null || b == null) return false;
		for(i in 0...3) if(a[i] != b[i]) return a[i] > b[i];
		return false;
	}

	static function get_canInstall():Bool
	{
		#if (windows && cpp)
		return release != null && release.url != null && release.digest != null && ~/^sha256:[a-f0-9]{64}$/i.match(Std.string(release.digest));
		#else
		return false;
		#end
	}

	public static function resetCheck():Void { checked = false; prompted = false; }
	public static function shouldPrompt():Bool return ClientPrefs.data.checkForUpdates && available && !prompted && !busy;

	public static function check():Void
	{
		#if CHECK_FOR_UPDATES
		if(checked || busy || !ClientPrefs.data.checkForUpdates) return;
		checked = true;
		#if (windows && cpp)
		if(!listening) { listening = true; FlxG.signals.preUpdate.add(poll); }
		busy = true;
		status = 'Checking for updates...';
		error = null;
		try {
			ensureWork();
			run('Check', function(data) {
				busy = false;
				if(data.ok != true) { fail(data.error); return; }
				var version = Std.string(data.version);
				if(versionParts(version) == null) { fail('Invalid release version.'); return; }
				release = data; latestVersion = version;
				available = isNewer(version, VERSION); prompted = false;
				status = available ? 'JASPER ' + version + ' is available.' : 'JASPER is up to date.';
				cleanup();
			});
		} catch(e:Dynamic) fail(Std.string(e));
		#else
		status = 'Automatic installation is available on Windows. Visit GitHub for releases.';
		#end
		#end
	}

	public static function download():Void
	{
		#if (windows && cpp)
		if(busy || ready || !available || !canInstall) return;
		busy = true; error = null;
		status = 'Downloading JASPER ' + latestVersion + '...';
		try {
			ensureWork();
			File.saveContent(work + '/request.json', Json.stringify({version:latestVersion, url:release.url, digest:release.digest, size:release.size, target:Path.directory(Sys.programPath())}));
			run('Prepare', function(data) {
				busy = false;
				if(work != null && FileSystem.exists(work + '/cancel')) { fail('Update cancelled.'); return; }
				if(data.ok != true) { fail(data.error); return; }
				ready = data.ready == true;
				status = 'Update verified. Ready to restart and install.';
			});
		} catch(e:Dynamic) fail(Std.string(e));
		#end
	}

	public static function cancel():Void
	{
		#if (windows && cpp)
		if(busy && work != null) File.saveContent(work + '/cancel', '');
		if(!busy) { ready = false; cleanup(); }
		#end
	}

	/** The installer waits for this process to exit before replacing the executable. */
	public static function install():Bool
	{
		#if (windows && cpp)
		if(!ready || busy || work == null) return false;
		if(Path.withoutDirectory(Sys.programPath()).toLowerCase() != 'jasperengine.exe') {
			error = 'Run JasperEngine.exe from its game folder to install updates.';
			return false;
		}
		try {
			ClientPrefs.saveSettings();
			var pid:Int = untyped __cpp__('(int)GetCurrentProcessId()');
			var command = '& ' + quote(work + '/Update.ps1') + ' -Mode Install -Request ' + quote(work + '/request.json') + ' -ParentId ' + pid;
			var bytes = new haxe.io.BytesOutput();
			haxe.Utf8.iter(command, function(code) {
				if(code > 0xFFFF) { code -= 0x10000; bytes.writeUInt16(0xD800 + (code >> 10)); bytes.writeUInt16(0xDC00 + (code & 1023)); }
				else bytes.writeUInt16(code);
			});
			var encoded = Base64.encode(bytes.getBytes());
			var start = '$$child = Start-Process -FilePath powershell.exe -WindowStyle Hidden -PassThru -ArgumentList "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand ' + encoded + '"; '
				+ '$$timer = [Diagnostics.Stopwatch]::StartNew(); while(!(Test-Path -LiteralPath ' + quote(work + '/installer-started') + ')) { '
				+ 'if($$child.HasExited -or $$timer.ElapsedMilliseconds -gt 10000) { exit 1 }; Start-Sleep -Milliseconds 100 }; exit 0';
			var launcher = new sys.io.Process('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command',
				start]);
			var code = launcher.exitCode(); launcher.close();
			if(code != 0) throw 'Could not start the update installer.';
			Sys.exit(0);
			return true;
		} catch(e:Dynamic) { error = Std.string(e); status = 'The update could not be installed.'; }
		#end
		return false;
	}

	#if (windows && cpp)
	static function quote(value:String):String return "'" + value.replace("'", "''") + "'";
	static function ensureWork():Void
	{
		if(work != null) return;
		var temp = Sys.getEnv('TEMP');
		if(temp == null) throw 'The Windows temporary folder is unavailable.';
		work = Path.join([temp, 'jasper-update-' + haxe.crypto.Sha256.encode(Std.string(Sys.time()) + Std.string(Math.random())).substr(0, 24)]);
		FileSystem.createDirectory(work);
		var script = haxe.Resource.getString('jasper-updater');
		if(script == null) throw 'The updater is missing from this build.';
		File.saveContent(work + '/Update.ps1', script);
	}
	static function run(mode:String, completed:Dynamic->Void):Void
	{
		var script = work + '/Update.ps1', request = work + '/request.json';
		Thread.create(function() {
			var data:Dynamic;
			try {
				var process = new sys.io.Process('powershell.exe', ['-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', script, '-Mode', mode, '-Request', request]);
				var output = process.stdout.readAll().toString();
				var details = process.stderr.readAll().toString();
				process.exitCode(); process.close();
				if(output.trim().length == 0) throw (details.length > 0 ? details : 'The updater returned no result.');
				data = Json.parse(output.trim());
			} catch(e:Dynamic) data = {ok:false, error:Std.string(e)};
			messages.add(function() completed(data));
		});
	}
	static function poll():Void
	{
		var next = messages.pop(false);
		while(next != null) { next(); next = messages.pop(false); }
		if(!busy || work == null) return;
		progressClock += FlxG.elapsed;
		if(progressClock < 0.5) return;
		progressClock = 0;
		var file = work + '/progress.json';
		if(FileSystem.exists(file)) try {
			var progress:Dynamic = Json.parse(File.getContent(file));
			status = progress.phase != null ? Std.string(progress.phase) : 'Downloading update: ' + Math.floor(progress.bytes * 100 / progress.total) + '%';
		} catch(e:Dynamic) {}
	}
	static function cleanup():Void
	{
		if(work == null) return;
		var folder = work; work = null;
		function remove(path:String):Void {
			if(FileSystem.isDirectory(path)) { for(child in FileSystem.readDirectory(path)) remove(path + '/' + child); FileSystem.deleteDirectory(path); }
			else FileSystem.deleteFile(path);
		}
		try remove(folder) catch(e:Dynamic) trace('Could not remove update cache: $e');
	}
	#end
	static function fail(message:Dynamic):Void
	{
		busy = false; ready = false; error = Std.string(message);
		status = 'Update unavailable: ' + error;
		trace(status);
		#if (windows && cpp) cleanup(); #end
	}
}
